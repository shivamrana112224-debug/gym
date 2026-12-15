import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/enums.dart';
import '../models/exercise.dart';
import '../models/workout_plan_models.dart';
import '../seed/ppl_seed_data.dart';

class PlanRepository {
  PlanRepository(this._dbHelper, {this.customBaseDirPath});

  final DatabaseHelper _dbHelper;
  final String? customBaseDirPath;

  Future<Database> get _db => _dbHelper.database;

  Future<Directory> _baseDir() async {
    if (customBaseDirPath != null) {
      final d = Directory(customBaseDirPath!);
      if (!d.existsSync()) d.createSync(recursive: true);
      return d;
    }
    return getApplicationDocumentsDirectory();
  }

  Future<File> resolveExerciseImage(String relativePath) async {
    final base = await _baseDir();
    return File(p.join(base.path, relativePath));
  }

  // ---------------------------------------------------------------------------
  // Plan CRUD
  // ---------------------------------------------------------------------------

  Future<List<WorkoutPlan>> getAllPlans({bool includeBuiltin = true}) async {
    final db = await _db;
    final rows = await db.query(
      'workout_plans',
      where: includeBuiltin ? null : 'is_default_builtin = 0',
      orderBy: 'is_active DESC, is_default_builtin ASC, id ASC',
    );
    final plans = <WorkoutPlan>[];
    for (final row in rows) {
      plans.add(await _hydratePlan(db, row));
    }
    return plans;
  }

  Future<WorkoutPlan?> getActivePlan() async {
    final db = await _db;
    final rows = await db.query(
      'workout_plans',
      where: 'is_active = 1',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydratePlan(db, rows.first);
  }

  Future<WorkoutPlan> _hydratePlan(
    DatabaseExecutor db,
    Map<String, Object?> row,
  ) async {
    final planId = row['id'] as int;
    final dayRows = await db.query(
      'workout_days',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'weekday ASC',
    );
    final days = <WorkoutDay>[];
    for (final dRow in dayRows) {
      final dayId = dRow['id'] as int;
      final exJoin = await db.rawQuery(
        '''
        SELECT pde.*, e.name AS e_name, e.asset_path AS e_asset,
               e.primary_muscle AS e_primary, e.secondary_muscles AS e_secondary,
               e.default_weight_type AS e_wt, e.is_unilateral AS e_uni,
               e.drop_set_eligible AS e_drop, e.notes AS e_notes,
               e.equipment_type AS e_equip, e.is_custom AS e_custom,
               e.is_archived AS e_arch, e.custom_image_path AS e_cimg,
               e.custom_thumbnail_path AS e_cthumb, e.default_sets AS e_dsets,
               e.default_rep_min AS e_dmin, e.default_rep_max AS e_dmax,
               e.default_rest AS e_drest, e.default_drop_stages AS e_dstages
        FROM plan_day_exercises pde
        INNER JOIN exercises e ON e.id = pde.exercise_id
        WHERE pde.day_id = ?
        ORDER BY pde.sort_order ASC
        ''',
        [dayId],
      );

      final exercises = exJoin.map((r) {
        final exercise = Exercise.fromMap({
          'id': r['exercise_id'],
          'name': r['e_name'],
          'asset_path': r['e_asset'],
          'primary_muscle': r['e_primary'],
          'secondary_muscles': r['e_secondary'],
          'default_weight_type': r['e_wt'],
          'is_unilateral': r['e_uni'],
          'drop_set_eligible': r['e_drop'],
          'notes': r['e_notes'],
          'equipment_type': r['e_equip'],
          'is_custom': r['e_custom'],
          'is_archived': r['e_arch'],
          'custom_image_path': r['e_cimg'],
          'custom_thumbnail_path': r['e_cthumb'],
          'default_sets': r['e_dsets'],
          'default_rep_min': r['e_dmin'],
          'default_rep_max': r['e_dmax'],
          'default_rest': r['e_drest'],
          'default_drop_stages': r['e_dstages'],
        });
        return PlanDayExercise(
          id: r['id'] as int,
          dayId: dayId,
          exerciseId: r['exercise_id'] as int,
          sortOrder: r['sort_order'] as int,
          prescribedSets: r['prescribed_sets'] as int,
          repRangeMin: r['rep_range_min'] as int,
          repRangeMax: r['rep_range_max'] as int,
          restReference: (r['rest_reference'] as String?) ?? '60–90 sec',
          dropSetEligible: (r['drop_set_eligible'] as int? ?? 0) == 1,
          defaultDropStages: (r['default_drop_stages'] as int?) ?? 1,
          exercise: exercise,
        );
      }).toList();

      days.add(
        WorkoutDay(
          id: dayId,
          planId: planId,
          weekday: dRow['weekday'] as int,
          name: dRow['name'] as String,
          subtitle: (dRow['subtitle'] as String?) ?? '',
          category: (dRow['category'] as String?) ?? 'push',
          targetMuscles: (dRow['target_muscles'] as String?) ?? '',
          estimatedDurationLabel:
              (dRow['estimated_duration_label'] as String?) ?? '~45–60 min',
          isRestDay: (dRow['is_rest_day'] as int? ?? 0) == 1,
          exercises: exercises,
        ),
      );
    }

    return WorkoutPlan(
      id: planId,
      name: row['name'] as String,
      description: (row['description'] as String?) ?? '',
      isDefaultBuiltin: (row['is_default_builtin'] as int? ?? 0) == 1,
      isActive: (row['is_active'] as int? ?? 0) == 1,
      version: (row['version'] as int?) ?? 1,
      createdAt: row['created_at'] as String,
      updatedAt: row['updated_at'] as String,
      days: days,
    );
  }

  Future<int> createPlan({
    required String name,
    String description = '',
    bool activateImmediately = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    late int planId;
    await db.transaction((txn) async {
      if (activateImmediately) {
        await txn.update('workout_plans', {'is_active': 0});
      }
      planId = await txn.insert('workout_plans', {
        'name': name.trim(),
        'description': description.trim(),
        'is_default_builtin': 0,
        'is_active': activateImmediately ? 1 : 0,
        'version': 1,
        'created_at': now,
        'updated_at': now,
      });

      const dayNames = [
        'Monday',
        'Tuesday',
        'Wednesday',
        'Thursday',
        'Friday',
        'Saturday',
        'Sunday',
      ];
      for (var wd = 1; wd <= 7; wd++) {
        final isRest = wd == 7;
        await txn.insert('workout_days', {
          'plan_id': planId,
          'weekday': wd,
          'name': isRest ? 'Rest / Recovery' : '${dayNames[wd - 1]} Workout',
          'subtitle': isRest ? 'Active Recovery' : 'Custom Day',
          'category': isRest ? 'rest' : 'push',
          'target_muscles': isRest ? 'Recovery' : 'Chest, Shoulders',
          'estimated_duration_label': isRest ? 'Recovery' : '~45–60 min',
          'is_rest_day': isRest ? 1 : 0,
        });
      }

      if (activateImmediately) {
        await _syncActivePlanToTemplates(txn, planId);
      }
    });
    return planId;
  }

  Future<void> renamePlan(
    int planId,
    String newName, {
    String? description,
  }) async {
    final db = await _db;
    await db.update(
      'workout_plans',
      {
        'name': newName.trim(),
        if (description != null) 'description': description.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ? AND is_default_builtin = 0',
      whereArgs: [planId],
    );
  }

  Future<int> duplicatePlan(int sourcePlanId, {String? newName}) async {
    final db = await _db;
    final plans = await db.query(
      'workout_plans',
      where: 'id = ?',
      whereArgs: [sourcePlanId],
      limit: 1,
    );
    if (plans.isEmpty) throw StateError('Source plan not found');
    final source = await _hydratePlan(db, plans.first);
    final now = DateTime.now().toIso8601String();

    late int newPlanId;
    await db.transaction((txn) async {
      newPlanId = await txn.insert('workout_plans', {
        'name': (newName ?? '${source.name} (Copy)').trim(),
        'description': source.description,
        'is_default_builtin': 0,
        'is_active': 0,
        'version': 1,
        'created_at': now,
        'updated_at': now,
      });
      for (final day in source.days) {
        final newDayId = await txn.insert('workout_days', {
          'plan_id': newPlanId,
          'weekday': day.weekday,
          'name': day.name,
          'subtitle': day.subtitle,
          'category': day.category,
          'target_muscles': day.targetMuscles,
          'estimated_duration_label': day.estimatedDurationLabel,
          'is_rest_day': day.isRestDay ? 1 : 0,
        });
        for (final ex in day.exercises) {
          await txn.insert('plan_day_exercises', {
            'day_id': newDayId,
            'exercise_id': ex.exerciseId,
            'sort_order': ex.sortOrder,
            'prescribed_sets': ex.prescribedSets,
            'rep_range_min': ex.repRangeMin,
            'rep_range_max': ex.repRangeMax,
            'rest_reference': ex.restReference,
            'drop_set_eligible': ex.dropSetEligible ? 1 : 0,
            'default_drop_stages': ex.defaultDropStages,
          });
        }
      }
    });
    return newPlanId;
  }

  Future<void> deletePlan(int planId) async {
    final db = await _db;
    final rows = await db.query(
      'workout_plans',
      where: 'id = ?',
      whereArgs: [planId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    if ((rows.first['is_default_builtin'] as int? ?? 0) == 1) {
      throw StateError('Built-in PPL plan cannot be deleted.');
    }
    final wasActive = (rows.first['is_active'] as int? ?? 0) == 1;
    await db.transaction((txn) async {
      await txn.delete('workout_plans', where: 'id = ?', whereArgs: [planId]);
      if (wasActive) {
        final fallback = await txn.query(
          'workout_plans',
          where: 'is_default_builtin = 0',
          orderBy: 'id ASC',
          limit: 1,
        );
        if (fallback.isNotEmpty) {
          final nextId = fallback.first['id'] as int;
          await txn.update(
            'workout_plans',
            {'is_active': 1},
            where: 'id = ?',
            whereArgs: [nextId],
          );
          await _syncActivePlanToTemplates(txn, nextId);
        }
      }
    });
  }

  Future<void> activatePlan(int planId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update('workout_plans', {'is_active': 0});
      await txn.update(
        'workout_plans',
        {'is_active': 1, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [planId],
      );
      await _syncActivePlanToTemplates(txn, planId);
    });
  }

  /// Restores the original 30-exercise / 80-set PPL plan into a fresh active
  /// working copy without deleting workout history, custom exercises, or nutrition.
  Future<int> restoreDefaultPplPlan() async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    late int restoredPlanId;
    await db.transaction((txn) async {
      // Restore original 30 exercises metadata (without touching custom exercises)
      for (final ex in PplSeedData.exercises) {
        final existing = await txn.query(
          'exercises',
          where: 'id = ?',
          whereArgs: [ex.id],
          limit: 1,
        );
        if (existing.isEmpty) {
          await txn.insert('exercises', ex.toMap());
        } else {
          await txn.update(
            'exercises',
            {
              'name': ex.name,
              'asset_path': ex.assetPath,
              'primary_muscle': ex.primaryMuscle,
              'secondary_muscles': ex.secondaryMuscles.join(','),
              'default_weight_type': ex.defaultWeightType.dbValue,
              'is_unilateral': ex.isUnilateral ? 1 : 0,
              'drop_set_eligible': ex.dropSetEligible ? 1 : 0,
              'notes': ex.notes,
              'is_archived': 0,
            },
            where: 'id = ?',
            whereArgs: [ex.id],
          );
        }
      }

      // Restore original 7 templates in-place (preserving workout_sessions FK)
      for (final t in PplSeedData.templates) {
        final existingT = await txn.query(
          'workout_templates',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [t.id],
          limit: 1,
        );
        if (existingT.isEmpty) {
          await txn.insert('workout_templates', t.toMap());
        } else {
          await txn.update(
            'workout_templates',
            {
              'weekday': t.weekday,
              'name': t.name,
              'subtitle': t.subtitle,
              'category': t.category.dbValue,
              'target_muscles': t.targetMuscles,
              'estimated_duration_label': t.estimatedDurationLabel,
            },
            where: 'id = ?',
            whereArgs: [t.id],
          );
        }
      }

      // Remove existing template exercises and re-seed original 30
      await txn.delete('workout_template_exercises');
      for (final te in PplSeedData.templateExercises) {
        await txn.insert('workout_template_exercises', te.toMap());
      }

      // Deactivate all plans and create/update a clean restored working plan
      await txn.update('workout_plans', {'is_active': 0});
      restoredPlanId = await txn.insert('workout_plans', {
        'name': '6-Day PPL Plan (Default)',
        'description':
            'Restored original 6-day Push Pull Legs plan (30 exercises, 80 sets).',
        'is_default_builtin': 0,
        'is_active': 1,
        'version': 1,
        'created_at': now,
        'updated_at': now,
      });

      final dayIdByTemplateId = <int, int>{};
      for (final t in PplSeedData.templates) {
        final dId = await txn.insert('workout_days', {
          'plan_id': restoredPlanId,
          'weekday': t.weekday,
          'name': t.name,
          'subtitle': t.subtitle,
          'category': t.category.dbValue,
          'target_muscles': t.targetMuscles,
          'estimated_duration_label': t.estimatedDurationLabel,
          'is_rest_day': t.category == WorkoutCategory.rest ? 1 : 0,
        });
        dayIdByTemplateId[t.id] = dId;
      }

      for (final te in PplSeedData.templateExercises) {
        final dayId = dayIdByTemplateId[te.templateId]!;
        await txn.insert('plan_day_exercises', {
          'day_id': dayId,
          'exercise_id': te.exerciseId,
          'sort_order': te.sortOrder,
          'prescribed_sets': te.prescribedSets,
          'rep_range_min': te.repRangeMin,
          'rep_range_max': te.repRangeMax,
          'rest_reference': te.restReference,
          'drop_set_eligible': te.dropSetEligible ? 1 : 0,
          'default_drop_stages': 1,
        });
      }
    });
    return restoredPlanId;
  }

  /// Syncs the active plan's weekdays 1..7 into `workout_templates` and
  /// `workout_template_exercises` so Today, History, and Analytics stay synced.
  Future<void> _syncActivePlanToTemplates(
    DatabaseExecutor txn,
    int planId,
  ) async {
    final days = await txn.query(
      'workout_days',
      where: 'plan_id = ?',
      whereArgs: [planId],
      orderBy: 'weekday ASC',
    );
    await txn.delete('workout_template_exercises');
    for (final d in days) {
      final weekday = d['weekday'] as int;
      final isRest = (d['is_rest_day'] as int? ?? 0) == 1;
      final rawCat = (d['category'] as String?) ?? 'push';
      final templateCat = isRest
          ? 'rest'
          : (rawCat == 'push' || rawCat == 'pull' || rawCat == 'legs')
          ? rawCat
          : 'push';

      await txn.update(
        'workout_templates',
        {
          'name': d['name'] as String,
          'subtitle': (d['subtitle'] as String?) ?? '',
          'category': templateCat,
          'target_muscles': (d['target_muscles'] as String?) ?? '',
          'estimated_duration_label':
              (d['estimated_duration_label'] as String?) ?? '~45–60 min',
        },
        where: 'weekday = ?',
        whereArgs: [weekday],
      );

      final tRows = await txn.query(
        'workout_templates',
        columns: ['id'],
        where: 'weekday = ?',
        whereArgs: [weekday],
        limit: 1,
      );
      if (tRows.isEmpty || isRest) continue;
      final templateId = tRows.first['id'] as int;

      final pdeRows = await txn.query(
        'plan_day_exercises',
        where: 'day_id = ?',
        whereArgs: [d['id'] as int],
        orderBy: 'sort_order ASC',
      );
      for (var i = 0; i < pdeRows.length; i++) {
        final pe = pdeRows[i];
        await txn.insert('workout_template_exercises', {
          'template_id': templateId,
          'exercise_id': pe['exercise_id'] as int,
          'sort_order': i + 1,
          'prescribed_sets': pe['prescribed_sets'] as int,
          'rep_range_min': pe['rep_range_min'] as int,
          'rep_range_max': pe['rep_range_max'] as int,
          'rest_reference': pe['rest_reference'] as String,
          'drop_set_eligible': pe['drop_set_eligible'] as int,
        });
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Workout Day & Exercise Assignment CRUD
  // ---------------------------------------------------------------------------

  Future<void> updateWorkoutDay({
    required int dayId,
    required String name,
    required String subtitle,
    required String category,
    required String targetMuscles,
    required bool isRestDay,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'workout_days',
        {
          'name': name.trim(),
          'subtitle': subtitle.trim(),
          'category': isRestDay ? 'rest' : category,
          'target_muscles': targetMuscles.trim(),
          'is_rest_day': isRestDay ? 1 : 0,
        },
        where: 'id = ?',
        whereArgs: [dayId],
      );
      final day = await txn.query(
        'workout_days',
        columns: ['plan_id'],
        where: 'id = ?',
        whereArgs: [dayId],
        limit: 1,
      );
      if (day.isNotEmpty) {
        final planId = day.first['plan_id'] as int;
        final plan = await txn.query(
          'workout_plans',
          columns: ['is_active'],
          where: 'id = ?',
          whereArgs: [planId],
          limit: 1,
        );
        if (plan.isNotEmpty && (plan.first['is_active'] as int? ?? 0) == 1) {
          await _syncActivePlanToTemplates(txn, planId);
        }
      }
    });
  }

  Future<void> addExerciseToDay({
    required int dayId,
    required Exercise exercise,
    int? prescribedSets,
    int? repRangeMin,
    int? repRangeMax,
    String? restReference,
    bool? dropSetEligible,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      final existing = await txn.rawQuery(
        'SELECT COALESCE(MAX(sort_order), 0) AS max_order FROM plan_day_exercises WHERE day_id = ?',
        [dayId],
      );
      final nextOrder = (existing.first['max_order'] as int? ?? 0) + 1;
      await txn.insert('plan_day_exercises', {
        'day_id': dayId,
        'exercise_id': exercise.id,
        'sort_order': nextOrder,
        'prescribed_sets': prescribedSets ?? exercise.defaultSets,
        'rep_range_min': repRangeMin ?? exercise.defaultRepMin,
        'rep_range_max': repRangeMax ?? exercise.defaultRepMax,
        'rest_reference': restReference ?? exercise.defaultRest,
        'drop_set_eligible': (dropSetEligible ?? exercise.dropSetEligible)
            ? 1
            : 0,
        'default_drop_stages': exercise.defaultDropStages,
      });
      await _resyncIfDayBelongsToActivePlan(txn, dayId);
    });
  }

  Future<void> updateDayExerciseTargets({
    required int planDayExerciseId,
    required int dayId,
    required int prescribedSets,
    required int repRangeMin,
    required int repRangeMax,
    required String restReference,
    required bool dropSetEligible,
    int defaultDropStages = 1,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update(
        'plan_day_exercises',
        {
          'prescribed_sets': prescribedSets,
          'rep_range_min': repRangeMin,
          'rep_range_max': repRangeMax,
          'rest_reference': restReference,
          'drop_set_eligible': dropSetEligible ? 1 : 0,
          'default_drop_stages': defaultDropStages,
        },
        where: 'id = ?',
        whereArgs: [planDayExerciseId],
      );
      await _resyncIfDayBelongsToActivePlan(txn, dayId);
    });
  }

  Future<void> removeExerciseFromDay({
    required int planDayExerciseId,
    required int dayId,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete(
        'plan_day_exercises',
        where: 'id = ?',
        whereArgs: [planDayExerciseId],
      );
      final remaining = await txn.query(
        'plan_day_exercises',
        where: 'day_id = ?',
        whereArgs: [dayId],
        orderBy: 'sort_order ASC',
      );
      for (var i = 0; i < remaining.length; i++) {
        await txn.update(
          'plan_day_exercises',
          {'sort_order': i + 1},
          where: 'id = ?',
          whereArgs: [remaining[i]['id'] as int],
        );
      }
      await _resyncIfDayBelongsToActivePlan(txn, dayId);
    });
  }

  Future<void> reorderDayExercises({
    required int dayId,
    required List<int> orderedPlanDayExerciseIds,
  }) async {
    final db = await _db;
    await db.transaction((txn) async {
      for (var i = 0; i < orderedPlanDayExerciseIds.length; i++) {
        await txn.update(
          'plan_day_exercises',
          {'sort_order': i + 1},
          where: 'id = ?',
          whereArgs: [orderedPlanDayExerciseIds[i]],
        );
      }
      await _resyncIfDayBelongsToActivePlan(txn, dayId);
    });
  }

  Future<void> _resyncIfDayBelongsToActivePlan(
    DatabaseExecutor txn,
    int dayId,
  ) async {
    final day = await txn.query(
      'workout_days',
      columns: ['plan_id'],
      where: 'id = ?',
      whereArgs: [dayId],
      limit: 1,
    );
    if (day.isEmpty) return;
    final planId = day.first['plan_id'] as int;
    final plan = await txn.query(
      'workout_plans',
      columns: ['is_active'],
      where: 'id = ?',
      whereArgs: [planId],
      limit: 1,
    );
    if (plan.isNotEmpty && (plan.first['is_active'] as int? ?? 0) == 1) {
      await _syncActivePlanToTemplates(txn, planId);
    }
  }

  // ---------------------------------------------------------------------------
  // Exercise CRUD + Custom Images
  // ---------------------------------------------------------------------------

  Future<List<Exercise>> getExercises({bool includeArchived = false}) async {
    final db = await _db;
    final rows = await db.query(
      'exercises',
      where: includeArchived ? null : 'is_archived = 0',
      orderBy: 'is_custom ASC, id ASC',
    );
    return rows.map(Exercise.fromMap).toList();
  }

  Future<int> createCustomExercise({
    required String name,
    required String primaryMuscle,
    List<String> secondaryMuscles = const [],
    String equipmentType = 'machine',
    WeightMeasurementType defaultWeightType =
        WeightMeasurementType.machineWeight,
    bool isUnilateral = false,
    bool dropSetEligible = false,
    int defaultSets = 3,
    int defaultRepMin = 8,
    int defaultRepMax = 12,
    String defaultRest = '60–90 sec',
    int defaultDropStages = 1,
    String notes = '',
    File? imageFile,
  }) async {
    final db = await _db;
    final maxRows = await db.rawQuery(
      'SELECT COALESCE(MAX(id), 30) AS max_id FROM exercises',
    );
    final nextId = (maxRows.first['max_id'] as int? ?? 30) + 1;

    String? customImg;
    String? customThumb;
    if (imageFile != null) {
      final saved = await _saveExerciseImageFiles(nextId, imageFile);
      customImg = saved.$1;
      customThumb = saved.$2;
    }

    await db.insert('exercises', {
      'id': nextId,
      'name': name.trim(),
      'asset_path': 'assets/exercises/default_exercise.webp',
      'primary_muscle': primaryMuscle,
      'secondary_muscles': secondaryMuscles.join(','),
      'default_weight_type': defaultWeightType.dbValue,
      'is_unilateral': isUnilateral ? 1 : 0,
      'drop_set_eligible': dropSetEligible ? 1 : 0,
      'notes': notes.trim(),
      'equipment_type': equipmentType,
      'is_custom': 1,
      'is_archived': 0,
      'custom_image_path': customImg,
      'custom_thumbnail_path': customThumb,
      'default_sets': defaultSets,
      'default_rep_min': defaultRepMin,
      'default_rep_max': defaultRepMax,
      'default_rest': defaultRest,
      'default_drop_stages': defaultDropStages,
    });
    return nextId;
  }

  Future<void> updateExercise(
    Exercise exercise, {
    File? newImageFile,
    bool clearCustomImage = false,
  }) async {
    final db = await _db;
    var customImg = exercise.customImagePath;
    var customThumb = exercise.customThumbnailPath;

    if (clearCustomImage) {
      customImg = null;
      customThumb = null;
    } else if (newImageFile != null) {
      final saved = await _saveExerciseImageFiles(exercise.id, newImageFile);
      customImg = saved.$1;
      customThumb = saved.$2;
    }

    await db.update(
      'exercises',
      {
        'name': exercise.name.trim(),
        'primary_muscle': exercise.primaryMuscle,
        'secondary_muscles': exercise.secondaryMuscles.join(','),
        'default_weight_type': exercise.defaultWeightType.dbValue,
        'is_unilateral': exercise.isUnilateral ? 1 : 0,
        'drop_set_eligible': exercise.dropSetEligible ? 1 : 0,
        'notes': exercise.notes.trim(),
        'equipment_type': exercise.equipmentType,
        'custom_image_path': customImg,
        'custom_thumbnail_path': customThumb,
        'default_sets': exercise.defaultSets,
        'default_rep_min': exercise.defaultRepMin,
        'default_rep_max': exercise.defaultRepMax,
        'default_rest': exercise.defaultRest,
        'default_drop_stages': exercise.defaultDropStages,
      },
      where: 'id = ?',
      whereArgs: [exercise.id],
    );
  }

  Future<int> duplicateExercise(Exercise source) async {
    return createCustomExercise(
      name: '${source.name} (Copy)',
      primaryMuscle: source.primaryMuscle,
      secondaryMuscles: source.secondaryMuscles,
      equipmentType: source.equipmentType,
      defaultWeightType: source.defaultWeightType,
      isUnilateral: source.isUnilateral,
      dropSetEligible: source.dropSetEligible,
      defaultSets: source.defaultSets,
      defaultRepMin: source.defaultRepMin,
      defaultRepMax: source.defaultRepMax,
      defaultRest: source.defaultRest,
      defaultDropStages: source.defaultDropStages,
      notes: source.notes,
    );
  }

  /// Archives an exercise if referenced by historical sessions, or deletes it
  /// cleanly if unused.
  Future<bool> archiveOrDeleteExercise(int exerciseId) async {
    final db = await _db;
    final usedInHistory = await db.query(
      'session_exercises',
      columns: ['id'],
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
      limit: 1,
    );
    if (usedInHistory.isNotEmpty) {
      await db.update(
        'exercises',
        {'is_archived': 1},
        where: 'id = ?',
        whereArgs: [exerciseId],
      );
      return false; // archived
    }
    await db.delete(
      'plan_day_exercises',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
    );
    await db.delete(
      'workout_template_exercises',
      where: 'exercise_id = ?',
      whereArgs: [exerciseId],
    );
    await db.delete('exercises', where: 'id = ?', whereArgs: [exerciseId]);
    return true; // deleted
  }

  Future<(String, String)> _saveExerciseImageFiles(
    int exerciseId,
    File sourceFile,
  ) async {
    final base = await _baseDir();
    final origDir = Directory(
      p.join(base.path, 'exercise_images', 'originals'),
    );
    final thumbDir = Directory(
      p.join(base.path, 'exercise_images', 'thumbnails'),
    );
    final heroDir = Directory(p.join(base.path, 'exercise_images', 'heroes'));
    await origDir.create(recursive: true);
    await thumbDir.create(recursive: true);
    await heroDir.create(recursive: true);

    final stamp = DateTime.now().millisecondsSinceEpoch;
    final bytes = await sourceFile.readAsBytes();
    final decoded = img.decodeImage(bytes);

    final heroRel = 'exercise_images/heroes/ex_${exerciseId}_$stamp.jpg';
    final thumbRel = 'exercise_images/thumbnails/ex_${exerciseId}_$stamp.jpg';
    final origRel = 'exercise_images/originals/ex_${exerciseId}_$stamp.jpg';

    await File(p.join(base.path, origRel)).writeAsBytes(bytes, flush: true);

    if (decoded != null) {
      final heroImg = decoded.width > 1280
          ? img.copyResize(decoded, width: 1280)
          : decoded;
      await File(
        p.join(base.path, heroRel),
      ).writeAsBytes(img.encodeJpg(heroImg, quality: 88), flush: true);
      final thumbImg = img.copyResize(decoded, width: 320);
      await File(
        p.join(base.path, thumbRel),
      ).writeAsBytes(img.encodeJpg(thumbImg, quality: 82), flush: true);
    } else {
      await File(p.join(base.path, heroRel)).writeAsBytes(bytes, flush: true);
      await File(p.join(base.path, thumbRel)).writeAsBytes(bytes, flush: true);
    }

    return (heroRel, thumbRel);
  }
}
