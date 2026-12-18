import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/enums.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import '../models/workout_template.dart';

class PreviousExercisePerformance {
  const PreviousExercisePerformance({
    required this.workoutDate,
    required this.weightType,
    required this.sets,
    required this.dropSets,
  });

  final String workoutDate;
  final WeightMeasurementType weightType;
  final List<WorkoutSet> sets;
  final List<DropSetEntry> dropSets;

  String get summaryText {
    if (sets.isEmpty) return 'No previous data';
    return sets
        .where((s) => s.weight != null && s.reps != null)
        .map((s) => '${_fmtWeight(s.weight!)} × ${s.reps}')
        .join(', ');
  }

  static String _fmtWeight(double w) =>
      w == w.roundToDouble() ? w.toInt().toString() : w.toString();
}

class WorkoutRepository {
  WorkoutRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;

  Future<Database> get _db => _dbHelper.database;

  Future<List<Exercise>> getAllExercises() async {
    final db = await _db;
    final rows = await db.query('exercises', orderBy: 'id ASC');
    return rows.map(Exercise.fromMap).toList();
  }

  Future<Exercise?> getExerciseById(int id) async {
    final db = await _db;
    final rows = await db.query(
      'exercises',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Exercise.fromMap(rows.first);
  }

  Future<List<WorkoutTemplate>> getAllTemplates() async {
    final db = await _db;
    final rows = await db.query('workout_templates', orderBy: 'weekday ASC');
    return rows.map(WorkoutTemplate.fromMap).toList();
  }

  Future<WorkoutTemplate> getTemplateForWeekday(int weekday) async {
    final db = await _db;
    final rows = await db.query(
      'workout_templates',
      where: 'weekday = ?',
      whereArgs: [weekday],
      limit: 1,
    );
    return WorkoutTemplate.fromMap(rows.first);
  }

  Future<List<WorkoutTemplateExercise>> getTemplateExercises(
    int templateId,
  ) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT wte.*, e.id AS e_id, e.name AS e_name, e.asset_path AS e_asset_path,
             e.primary_muscle AS e_primary_muscle, e.secondary_muscles AS e_secondary_muscles,
             e.default_weight_type AS e_default_weight_type, e.is_unilateral AS e_is_unilateral,
             e.drop_set_eligible AS e_drop_set_eligible, e.notes AS e_notes
      FROM workout_template_exercises wte
      INNER JOIN exercises e ON e.id = wte.exercise_id
      WHERE wte.template_id = ?
      ORDER BY wte.sort_order ASC
    ''',
      [templateId],
    );

    return rows.map((row) {
      final exercise = Exercise(
        id: row['e_id'] as int,
        name: row['e_name'] as String,
        assetPath: row['e_asset_path'] as String,
        primaryMuscle: row['e_primary_muscle'] as String,
        secondaryMuscles: (row['e_secondary_muscles'] as String? ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        defaultWeightType: WeightMeasurementType.fromDbValue(
          row['e_default_weight_type'] as String,
        ),
        isUnilateral: (row['e_is_unilateral'] as int? ?? 0) == 1,
        dropSetEligible: (row['e_drop_set_eligible'] as int? ?? 0) == 1,
        notes: row['e_notes'] as String? ?? '',
      );
      return WorkoutTemplateExercise.fromMap(row, exercise: exercise);
    }).toList();
  }

  Future<WorkoutSession?> getSessionForDate(
    String workoutDate, {
    int? templateId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'workout_sessions',
      where: templateId != null
          ? 'workout_date = ? AND template_id = ?'
          : 'workout_date = ?',
      whereArgs: templateId != null ? [workoutDate, templateId] : [workoutDate],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSession(db, rows.first);
  }

  Future<WorkoutSession?> getActiveInProgressSession() async {
    final db = await _db;
    final rows = await db.query(
      'workout_sessions',
      where: 'status = ?',
      whereArgs: [SessionStatus.inProgress.dbValue],
      orderBy: 'updated_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSession(db, rows.first);
  }

  Future<WorkoutSession?> getSessionById(int sessionId) async {
    final db = await _db;
    final rows = await db.query(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSession(db, rows.first);
  }

  Future<WorkoutSession> startOrResumeSession({
    required int templateId,
    required String workoutDate,
  }) async {
    final existing = await getSessionForDate(
      workoutDate,
      templateId: templateId,
    );
    if (existing != null) {
      return existing;
    }

    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final templateExercises = await getTemplateExercises(templateId);

    final sessionId = await db.transaction((txn) async {
      final id = await txn.insert('workout_sessions', {
        'template_id': templateId,
        'workout_date': workoutDate,
        'status': SessionStatus.inProgress.dbValue,
        'started_at': now,
        'completed_at': null,
        'notes': '',
        'created_at': now,
        'updated_at': now,
      });

      for (final te in templateExercises) {
        final seId = await txn.insert('session_exercises', {
          'session_id': id,
          'exercise_id': te.exerciseId,
          'sort_order': te.sortOrder,
          'prescribed_sets': te.prescribedSets,
          'rep_range_min': te.repRangeMin,
          'rep_range_max': te.repRangeMax,
          'rest_reference': te.restReference,
          'weight_type':
              (te.exercise?.defaultWeightType ??
                      WeightMeasurementType.machineWeight)
                  .dbValue,
          'created_at': now,
          'updated_at': now,
        });

        for (int setNum = 1; setNum <= te.prescribedSets; setNum++) {
          await txn.insert('workout_sets', {
            'session_exercise_id': seId,
            'set_number': setNum,
            'weight': null,
            'reps': null,
            'is_completed': 0,
            'created_at': now,
            'updated_at': now,
          });
        }
      }

      return id;
    });

    return (await getSessionById(sessionId))!;
  }

  Future<void> updateSet(WorkoutSet set) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update(
        'workout_sets',
        {
          'weight': set.weight,
          'reps': set.reps,
          'is_completed': set.isCompleted ? 1 : 0,
          'had_support': set.hadSupport ? 1 : 0,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [set.id],
      );
      await txn.rawUpdate(
        '''
        UPDATE workout_sessions
        SET updated_at = ?
        WHERE id = (SELECT session_id FROM session_exercises WHERE id = ?)
        ''',
        [now, set.sessionExerciseId],
      );
    });
  }

  Future<void> updateSessionExerciseWeightType(
    int sessionExerciseId,
    WeightMeasurementType weightType,
  ) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'session_exercises',
      {'weight_type': weightType.dbValue, 'updated_at': now},
      where: 'id = ?',
      whereArgs: [sessionExerciseId],
    );
  }

  Future<DropSetEntry> saveDropSet(
    DropSetEntry entry, {
    bool allowAnyExercise = false,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();

    if (!allowAnyExercise) {
      // Enforce drop-set eligibility when requested.
      final eligibleRows = await db.rawQuery(
        '''
        SELECT e.drop_set_eligible
        FROM session_exercises se
        INNER JOIN exercises e ON e.id = se.exercise_id
        WHERE se.id = ?
        LIMIT 1
      ''',
        [entry.sessionExerciseId],
      );
      if (eligibleRows.isEmpty ||
          (eligibleRows.first['drop_set_eligible'] as int? ?? 0) != 1) {
        throw StateError('Drop sets are not allowed for this exercise.');
      }
    }

    int? targetId = entry.id;
    if (targetId == null) {
      final existing = await db.query(
        'drop_sets',
        columns: ['id'],
        where: 'session_exercise_id = ? AND stage_number = ?',
        whereArgs: [entry.sessionExerciseId, entry.stageNumber],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        targetId = existing.first['id'] as int;
      }
    }

    if (targetId == null) {
      final id = await db.insert('drop_sets', {
        'session_exercise_id': entry.sessionExerciseId,
        'stage_number': entry.stageNumber,
        'weight': entry.weight,
        'reps': entry.reps,
        'is_completed': entry.isCompleted ? 1 : 0,
        'created_at': now,
        'updated_at': now,
      });
      return entry.copyWith(id: id, createdAt: now, updatedAt: now);
    } else {
      await db.update(
        'drop_sets',
        {
          'stage_number': entry.stageNumber,
          'weight': entry.weight,
          'reps': entry.reps,
          'is_completed': entry.isCompleted ? 1 : 0,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [targetId],
      );
      return entry.copyWith(id: targetId, updatedAt: now);
    }
  }

  Future<void> deleteDropSet(int dropSetId) async {
    final db = await _db;
    await db.delete('drop_sets', where: 'id = ?', whereArgs: [dropSetId]);
  }

  Future<void> deleteDropSetsForExercise(int sessionExerciseId) async {
    final db = await _db;
    await db.delete(
      'drop_sets',
      where: 'session_exercise_id = ?',
      whereArgs: [sessionExerciseId],
    );
  }

  Future<WorkoutSet> addWorkingSet(int sessionExerciseId) async {
    final db = await _db;
    final rows = await db.rawQuery(
      'SELECT COALESCE(MAX(set_number), 0) AS max_set FROM workout_sets WHERE session_exercise_id = ?',
      [sessionExerciseId],
    );
    final nextNum = (rows.first['max_set'] as int? ?? 0) + 1;
    final now = DateTime.now().toIso8601String();
    final id = await db.insert('workout_sets', {
      'session_exercise_id': sessionExerciseId,
      'set_number': nextNum,
      'is_completed': 0,
      'created_at': now,
      'updated_at': now,
    });
    return WorkoutSet(
      id: id,
      sessionExerciseId: sessionExerciseId,
      setNumber: nextNum,
      isCompleted: false,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> removeLastWorkingSet(int sessionExerciseId) async {
    final db = await _db;
    final rows = await db.query(
      'workout_sets',
      where: 'session_exercise_id = ?',
      whereArgs: [sessionExerciseId],
      orderBy: 'set_number DESC',
      limit: 1,
    );
    if (rows.isNotEmpty) {
      await db.delete(
        'workout_sets',
        where: 'id = ?',
        whereArgs: [rows.first['id'] as int],
      );
    }
  }

  Future<WorkoutSession> completeSession(
    int sessionId, {
    required bool asPartial,
    String? notes,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final status = asPartial ? SessionStatus.partial : SessionStatus.completed;
    await db.update(
      'workout_sessions',
      {
        'status': status.dbValue,
        'completed_at': now,
        if (notes != null) 'notes': notes,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
    return (await getSessionById(sessionId))!;
  }

  Future<void> reopenSession(int sessionId) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'workout_sessions',
      {
        'status': SessionStatus.inProgress.dbValue,
        'completed_at': null,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> updateSessionMetadata(
    int sessionId, {
    SessionStatus? status,
    String? notes,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.update(
      'workout_sessions',
      {
        if (status != null) 'status': status.dbValue,
        if (notes != null) 'notes': notes,
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> deleteSession(int sessionId) async {
    final db = await _db;
    await db.delete(
      'workout_sessions',
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<PreviousExercisePerformance?> getPreviousExercisePerformance(
    int exerciseId, {
    required String beforeDate,
    int? excludeSessionId,
  }) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT se.id AS se_id, se.weight_type, ws.workout_date
      FROM session_exercises se
      INNER JOIN workout_sessions ws ON ws.id = se.session_id
      INNER JOIN workout_sets wset ON wset.session_exercise_id = se.id
      WHERE se.exercise_id = ?
        AND ws.workout_date <= ?
        ${excludeSessionId != null ? 'AND ws.id != ?' : ''}
        AND wset.is_completed = 1
      GROUP BY se.id
      ORDER BY ws.workout_date DESC, ws.id DESC
      LIMIT 1
    ''',
      [exerciseId, beforeDate, if (excludeSessionId != null) excludeSessionId],
    );

    if (rows.isEmpty) return null;
    final seId = rows.first['se_id'] as int;
    final date = rows.first['workout_date'] as String;
    final weightType = WeightMeasurementType.fromDbValue(
      rows.first['weight_type'] as String,
    );

    final setRows = await db.query(
      'workout_sets',
      where: 'session_exercise_id = ? AND is_completed = 1',
      whereArgs: [seId],
      orderBy: 'set_number ASC',
    );
    final dropRows = await db.query(
      'drop_sets',
      where: 'session_exercise_id = ? AND is_completed = 1',
      whereArgs: [seId],
      orderBy: 'stage_number ASC',
    );

    return PreviousExercisePerformance(
      workoutDate: date,
      weightType: weightType,
      sets: setRows.map(WorkoutSet.fromMap).toList(),
      dropSets: dropRows.map(DropSetEntry.fromMap).toList(),
    );
  }

  Future<WorkoutSession?> getPreviousEquivalentSession(
    int templateId, {
    required String beforeDate,
    int? excludeSessionId,
  }) async {
    final db = await _db;
    final rows = await db.query(
      'workout_sessions',
      where:
          'template_id = ? AND workout_date <= ? AND status != ? ${excludeSessionId != null ? 'AND id != ?' : ''}',
      whereArgs: [
        templateId,
        beforeDate,
        SessionStatus.inProgress.dbValue,
        if (excludeSessionId != null) excludeSessionId,
      ],
      orderBy: 'workout_date DESC, id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateSession(db, rows.first);
  }

  Future<List<WorkoutSession>> getAllSessions({
    String? startDate,
    String? endDate,
  }) async {
    final db = await _db;
    final whereClauses = <String>[];
    final args = <Object?>[];

    if (startDate != null) {
      whereClauses.add('workout_date >= ?');
      args.add(startDate);
    }
    if (endDate != null) {
      whereClauses.add('workout_date <= ?');
      args.add(endDate);
    }

    final rows = await db.query(
      'workout_sessions',
      where: whereClauses.isEmpty ? null : whereClauses.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'workout_date DESC, id DESC',
    );

    final sessions = <WorkoutSession>[];
    for (final row in rows) {
      sessions.add(await _hydrateSession(db, row));
    }
    return sessions;
  }

  Future<String?> getSetting(String key) async {
    final db = await _db;
    final rows = await db.query(
      'app_settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.insert('app_settings', {
      'key': key,
      'value': value,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<WorkoutSession> _hydrateSession(
    Database db,
    Map<String, Object?> sessionRow,
  ) async {
    final templateRows = await db.query(
      'workout_templates',
      where: 'id = ?',
      whereArgs: [sessionRow['template_id']],
      limit: 1,
    );
    final template = templateRows.isEmpty
        ? null
        : WorkoutTemplate.fromMap(templateRows.first);

    final seRows = await db.rawQuery(
      '''
      SELECT se.*, e.id AS e_id, e.name AS e_name, e.asset_path AS e_asset_path,
             e.primary_muscle AS e_primary_muscle, e.secondary_muscles AS e_secondary_muscles,
             e.default_weight_type AS e_default_weight_type, e.is_unilateral AS e_is_unilateral,
             e.drop_set_eligible AS e_drop_set_eligible, e.notes AS e_notes
      FROM session_exercises se
      INNER JOIN exercises e ON e.id = se.exercise_id
      WHERE se.session_id = ?
      ORDER BY se.sort_order ASC
    ''',
      [sessionRow['id']],
    );

    final exercises = <SessionExercise>[];
    for (final seRow in seRows) {
      final seId = seRow['id'] as int;
      final setRows = await db.query(
        'workout_sets',
        where: 'session_exercise_id = ?',
        whereArgs: [seId],
        orderBy: 'set_number ASC',
      );
      final dropRows = await db.query(
        'drop_sets',
        where: 'session_exercise_id = ?',
        whereArgs: [seId],
        orderBy: 'stage_number ASC',
      );

      final exercise = Exercise(
        id: seRow['e_id'] as int,
        name: seRow['e_name'] as String,
        assetPath: seRow['e_asset_path'] as String,
        primaryMuscle: seRow['e_primary_muscle'] as String,
        secondaryMuscles: (seRow['e_secondary_muscles'] as String? ?? '')
            .split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList(),
        defaultWeightType: WeightMeasurementType.fromDbValue(
          seRow['e_default_weight_type'] as String,
        ),
        isUnilateral: (seRow['e_is_unilateral'] as int? ?? 0) == 1,
        dropSetEligible: (seRow['e_drop_set_eligible'] as int? ?? 0) == 1,
        notes: seRow['e_notes'] as String? ?? '',
      );

      exercises.add(
        SessionExercise.fromMap(
          seRow,
          exercise: exercise,
          sets: setRows.map(WorkoutSet.fromMap).toList(),
          dropSets: dropRows.map(DropSetEntry.fromMap).toList(),
        ),
      );
    }

    return WorkoutSession.fromMap(
      sessionRow,
      template: template,
      exercises: exercises,
    );
  }
}
