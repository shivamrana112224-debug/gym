import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/body_measurement_part.dart';

class BodyWeightLog {
  const BodyWeightLog({
    this.id,
    required this.logDate,
    required this.weightKg,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String logDate;
  final double weightKg;
  final String notes;
  final String createdAt;
  final String updatedAt;

  factory BodyWeightLog.fromMap(Map<String, Object?> map) => BodyWeightLog(
    id: map['id'] as int?,
    logDate: map['log_date'] as String,
    weightKg: (map['weight_kg'] as num).toDouble(),
    notes: (map['notes'] as String?) ?? '',
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
  );
}

class BodyMeasurementLog {
  const BodyMeasurementLog({
    this.id,
    required this.logDate,
    this.unit = 'cm',
    this.chest,
    this.shoulders,
    this.waist,
    this.hips,
    this.leftBiceps,
    this.rightBiceps,
    this.leftForearm,
    this.rightForearm,
    this.leftThigh,
    this.rightThigh,
    this.leftCalf,
    this.rightCalf,
    this.neck,
    this.bodyFatPct,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String logDate;
  final String unit;
  final double? chest;
  final double? shoulders;
  final double? waist;
  final double? hips;
  final double? leftBiceps;
  final double? rightBiceps;
  final double? leftForearm;
  final double? rightForearm;
  final double? leftThigh;
  final double? rightThigh;
  final double? leftCalf;
  final double? rightCalf;
  final double? neck;
  final double? bodyFatPct;
  final String notes;
  final String createdAt;
  final String updatedAt;

  factory BodyMeasurementLog.fromMap(Map<String, Object?> map) =>
      BodyMeasurementLog(
        id: map['id'] as int?,
        logDate: map['log_date'] as String,
        unit: (map['unit'] as String?) ?? 'cm',
        chest: (map['chest'] as num?)?.toDouble(),
        shoulders: (map['shoulders'] as num?)?.toDouble(),
        waist: (map['waist'] as num?)?.toDouble(),
        hips: (map['hips'] as num?)?.toDouble(),
        leftBiceps: (map['left_biceps'] as num?)?.toDouble(),
        rightBiceps: (map['right_biceps'] as num?)?.toDouble(),
        leftForearm: (map['left_forearm'] as num?)?.toDouble(),
        rightForearm: (map['right_forearm'] as num?)?.toDouble(),
        leftThigh: (map['left_thigh'] as num?)?.toDouble(),
        rightThigh: (map['right_thigh'] as num?)?.toDouble(),
        leftCalf: (map['left_calf'] as num?)?.toDouble(),
        rightCalf: (map['right_calf'] as num?)?.toDouble(),
        neck: (map['neck'] as num?)?.toDouble(),
        bodyFatPct: (map['body_fat_pct'] as num?)?.toDouble(),
        notes: (map['notes'] as String?) ?? '',
        createdAt: map['created_at'] as String,
        updatedAt: map['updated_at'] as String,
      );
}

class BodyProgressRepository {
  BodyProgressRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;
  Future<Database> get _db => _dbHelper.database;

  // ---------------------------------------------------------------------------
  // Body Weight CRUD & Averages
  // ---------------------------------------------------------------------------

  Future<List<BodyWeightLog>> getAllWeightLogs() async {
    final db = await _db;
    final rows = await db.query(
      'body_weight_logs',
      orderBy: 'log_date DESC, id DESC',
    );
    return rows.map(BodyWeightLog.fromMap).toList();
  }

  Future<int> saveWeightLog(BodyWeightLog log) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    if (log.id == null) {
      return db.insert('body_weight_logs', {
        'log_date': log.logDate,
        'weight_kg': log.weightKg,
        'notes': log.notes.trim(),
        'created_at': now,
        'updated_at': now,
      });
    }
    await db.update(
      'body_weight_logs',
      {
        'log_date': log.logDate,
        'weight_kg': log.weightKg,
        'notes': log.notes.trim(),
        'updated_at': now,
      },
      where: 'id = ?',
      whereArgs: [log.id],
    );
    return log.id!;
  }

  Future<void> deleteWeightLog(int id) async {
    final db = await _db;
    await db.delete('body_weight_logs', where: 'id = ?', whereArgs: [id]);
  }

  /// Aggregates multiple same-day entries by daily mean before computing
  /// weekly averages so same-day duplicates do not skew weekly trends.
  List<({String weekLabel, double avgKg, double? changeKg})>
  computeWeeklyAverages(List<BodyWeightLog> logsNewestFirst) {
    if (logsNewestFirst.isEmpty) return const [];

    // 1. Daily mean
    final dailySums = <String, List<double>>{};
    for (final l in logsNewestFirst) {
      dailySums.putIfAbsent(l.logDate, () => []).add(l.weightKg);
    }
    final dailyMeans = <({DateTime date, double avg})>[];
    for (final entry in dailySums.entries) {
      final dt = DateTime.tryParse(entry.key);
      if (dt == null) continue;
      final mean = entry.value.reduce((a, b) => a + b) / entry.value.length;
      dailyMeans.add((date: dt, avg: mean));
    }
    dailyMeans.sort((a, b) => a.date.compareTo(b.date));

    // 2. Group by Monday week start
    final weeklyBuckets = <String, List<double>>{};
    for (final d in dailyMeans) {
      final monday = d.date.subtract(Duration(days: d.date.weekday - 1));
      final key = DateFormat('yyyy-MM-dd').format(monday);
      weeklyBuckets.putIfAbsent(key, () => []).add(d.avg);
    }

    final result = <({String weekLabel, double avgKg, double? changeKg})>[];
    double? prevAvg;
    for (final e in weeklyBuckets.entries) {
      final avg = e.value.reduce((a, b) => a + b) / e.value.length;
      final change = prevAvg != null ? avg - prevAvg : null;
      result.add((weekLabel: e.key, avgKg: avg, changeKg: change));
      prevAvg = avg;
    }
    return result.reversed.toList();
  }

  // ---------------------------------------------------------------------------
  // Body Measurements CRUD
  // ---------------------------------------------------------------------------

  Future<List<BodyMeasurementLog>> getAllMeasurementLogs() async {
    final db = await _db;
    final rows = await db.query(
      'body_measurement_logs',
      orderBy: 'log_date DESC, id DESC',
    );
    return rows.map(BodyMeasurementLog.fromMap).toList();
  }

  Future<int> saveMeasurementLog(BodyMeasurementLog log) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final map = {
      'log_date': log.logDate,
      'unit': log.unit,
      'chest': log.chest,
      'shoulders': log.shoulders,
      'waist': log.waist,
      'hips': log.hips,
      'left_biceps': log.leftBiceps,
      'right_biceps': log.rightBiceps,
      'left_forearm': log.leftForearm,
      'right_forearm': log.rightForearm,
      'left_thigh': log.leftThigh,
      'right_thigh': log.rightThigh,
      'left_calf': log.leftCalf,
      'right_calf': log.rightCalf,
      'neck': log.neck,
      'body_fat_pct': log.bodyFatPct,
      'notes': log.notes.trim(),
      'updated_at': now,
    };
    if (log.id == null) {
      map['created_at'] = now;
      return db.insert('body_measurement_logs', map);
    }
    await db.update(
      'body_measurement_logs',
      map,
      where: 'id = ?',
      whereArgs: [log.id],
    );
    return log.id!;
  }

  Future<void> deleteMeasurementLog(int id) async {
    final db = await _db;
    await db.delete('body_measurement_logs', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Granular Body Measurement Records (v4+)
  // ---------------------------------------------------------------------------

  Future<List<BodyMeasurementRecord>> getAllMeasurementRecords({
    String? partKey,
    String? startYmd,
    String? endYmd,
  }) async {
    final db = await _db;
    final whereParts = <String>[];
    final args = <Object?>[];

    if (partKey != null && partKey.isNotEmpty) {
      whereParts.add('part_key = ?');
      args.add(partKey);
    }
    if (startYmd != null && startYmd.isNotEmpty) {
      whereParts.add('substr(recorded_at, 1, 10) >= ?');
      args.add(startYmd);
    }
    if (endYmd != null && endYmd.isNotEmpty) {
      whereParts.add('substr(recorded_at, 1, 10) <= ?');
      args.add(endYmd);
    }

    final rows = await db.query(
      'body_measurement_records',
      where: whereParts.isEmpty ? null : whereParts.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'recorded_at DESC, id DESC',
    );
    return rows.map(BodyMeasurementRecord.fromMap).toList();
  }

  Future<int> saveMeasurementRecord(BodyMeasurementRecord record) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final map = <String, Object?>{
      'session_id': record.sessionId,
      'part_key': record.partKey,
      'side': record.side,
      'value_cm': record.valueCm,
      'condition': record.condition,
      'recorded_at': record.recordedAt,
      'notes': record.notes.trim(),
      'updated_at': now,
    };
    if (record.id == null) {
      map['created_at'] = now;
      return db.insert('body_measurement_records', map);
    }
    await db.update(
      'body_measurement_records',
      map,
      where: 'id = ?',
      whereArgs: [record.id],
    );
    return record.id!;
  }

  Future<int> saveBatchMeasurementRecords(
    List<BodyMeasurementRecord> records,
  ) async {
    if (records.isEmpty) return 0;
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final sessionId = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((txn) async {
      for (final r in records) {
        await txn.insert('body_measurement_records', {
          'session_id': r.sessionId ?? sessionId,
          'part_key': r.partKey,
          'side': r.side,
          'value_cm': r.valueCm,
          'condition': r.condition,
          'recorded_at': r.recordedAt,
          'notes': r.notes.trim(),
          'created_at': now,
          'updated_at': now,
        });
      }
    });
    return sessionId;
  }

  Future<void> deleteMeasurementRecord(int id) async {
    final db = await _db;
    await db.delete(
      'body_measurement_records',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<Map<String, String>> getBodySettings() async {
    final db = await _db;
    final rows = await db.query(
      'app_settings',
      where: 'key IN (?, ?, ?, ?)',
      whereArgs: [
        'measurement_unit',
        'body_weight_unit',
        'user_height_cm',
        'target_weight_kg',
      ],
    );
    final map = <String, String>{
      'measurement_unit': 'cm',
      'body_weight_unit': 'kg',
      'user_height_cm': '',
      'target_weight_kg': '',
    };
    for (final r in rows) {
      map[r['key'] as String] = (r['value'] as String?) ?? '';
    }
    return map;
  }

  Future<void> saveBodySetting(String key, String value) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    await db.insert('app_settings', {
      'key': key,
      'value': value,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Latest record per partKey (records are assumed sorted newest-first).
  static Map<String, BodyMeasurementRecord> latestByPart(
    List<BodyMeasurementRecord> records,
  ) {
    final map = <String, BodyMeasurementRecord>{};
    for (final r in records) {
      map.putIfAbsent(r.partKey, () => r);
    }
    return map;
  }

  /// Previous record for [partKey] matching [condition] (prevents comparing relaxed vs flexed).
  static BodyMeasurementRecord? previousForPart(
    List<BodyMeasurementRecord> records,
    String partKey, {
    String? condition,
  }) {
    final matching = records.where((r) {
      if (r.partKey != partKey) return false;
      if (condition != null && r.condition != condition) return false;
      return true;
    }).toList();
    if (matching.length < 2) return null;
    return matching[1];
  }

  /// Symmetry comparisons preferring same-date pairs and matching condition.
  static List<SymmetryComparison> computeSymmetry(
    List<BodyMeasurementRecord> records,
  ) {
    final result = <SymmetryComparison>[];
    for (final pair in BodyPartsCatalog.symmetryPairs) {
      final leftList = records.where((r) => r.partKey == pair.$2).toList();
      final rightList = records.where((r) => r.partKey == pair.$3).toList();
      if (leftList.isEmpty || rightList.isEmpty) continue;

      BodyMeasurementRecord? chosenL;
      BodyMeasurementRecord? chosenR;

      // Prefer same-date & same-condition pair
      for (final l in leftList) {
        final match = rightList.where((r) {
          if (r.dateYmd != l.dateYmd) return false;
          if (l.condition != 'none' &&
              r.condition != 'none' &&
              l.condition != r.condition) {
            return false;
          }
          return true;
        }).firstOrNull;
        if (match != null) {
          chosenL = l;
          chosenR = match;
          break;
        }
      }

      // Fallback to latest matching condition
      if (chosenL == null || chosenR == null) {
        final l = leftList.first;
        final match = rightList.where((r) {
          if (l.condition != 'none' &&
              r.condition != 'none' &&
              l.condition != r.condition) {
            return false;
          }
          return true;
        }).firstOrNull;
        if (match == null) continue;
        chosenL = l;
        chosenR = match;
      }

      final avg = (chosenL.valueCm + chosenR.valueCm) / 2.0;
      if (avg <= 0) continue;
      final absDiff = (chosenL.valueCm - chosenR.valueCm).abs();
      final pctDiff = (absDiff / avg) * 100.0;

      result.add(
        SymmetryComparison(
          title: pair.$1,
          leftKey: pair.$2,
          rightKey: pair.$3,
          leftCm: chosenL.valueCm,
          rightCm: chosenR.valueCm,
          leftDate: chosenL.dateYmd,
          rightDate: chosenR.dateYmd,
          absDiffCm: absDiff,
          pctDiff: pctDiff,
        ),
      );
    }
    return result;
  }
}

class BodyMeasurementRecord {
  const BodyMeasurementRecord({
    this.id,
    this.sessionId,
    required this.partKey,
    this.side = 'none',
    required this.valueCm,
    this.condition = 'none',
    required this.recordedAt,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int? sessionId;
  final String partKey;
  final String side; // 'left' | 'right' | 'none'
  final double valueCm;
  final String condition; // 'relaxed' | 'flexed' | 'none'
  final String recordedAt; // ISO-8601
  final String notes;
  final String createdAt;
  final String updatedAt;

  String get dateYmd =>
      recordedAt.length >= 10 ? recordedAt.substring(0, 10) : recordedAt;

  factory BodyMeasurementRecord.fromMap(Map<String, Object?> map) {
    return BodyMeasurementRecord(
      id: map['id'] as int?,
      sessionId: map['session_id'] as int?,
      partKey: map['part_key'] as String,
      side: (map['side'] as String?) ?? 'none',
      valueCm: (map['value_cm'] as num).toDouble(),
      condition: (map['condition'] as String?) ?? 'none',
      recordedAt: map['recorded_at'] as String,
      notes: (map['notes'] as String?) ?? '',
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class SymmetryComparison {
  const SymmetryComparison({
    required this.title,
    required this.leftKey,
    required this.rightKey,
    required this.leftCm,
    required this.rightCm,
    required this.leftDate,
    required this.rightDate,
    required this.absDiffCm,
    required this.pctDiff,
  });

  final String title;
  final String leftKey;
  final String rightKey;
  final double leftCm;
  final double rightCm;
  final String leftDate;
  final String rightDate;
  final double absDiffCm;
  final double pctDiff;

  bool get sameDate => leftDate == rightDate;
}
