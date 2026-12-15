import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';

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
}
