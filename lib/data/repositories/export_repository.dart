import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/database/database_helper.dart';

class ExportConfig {
  const ExportConfig({
    required this.startDate,
    required this.endDate,
    this.compareStartDate,
    this.compareEndDate,
    this.includeWorkouts = true,
    this.includeNutrition = true,
    this.includeBodyWeight = true,
    this.includeMeasurements = true,
    this.includePhysiquePhotos = false,
  });

  final DateTime startDate;
  final DateTime endDate;
  final DateTime? compareStartDate;
  final DateTime? compareEndDate;
  final bool includeWorkouts;
  final bool includeNutrition;
  final bool includeBodyWeight;
  final bool includeMeasurements;
  final bool includePhysiquePhotos;
}

class PeriodSummaryData {
  const PeriodSummaryData({
    required this.startStr,
    required this.endStr,
    required this.workoutsCount,
    required this.completedSets,
    required this.totalReps,
    required this.dropSetsCount,
    required this.trainingVolumeKg,
    required this.loggedNutritionDays,
    required this.avgDailyCalories,
    required this.avgDailyProtein,
    required this.avgDailyCarbs,
    required this.avgDailyFats,
    required this.avgWaterMl,
    required this.startWeightKg,
    required this.endWeightKg,
    required this.avgWeightKg,
  });

  final String startStr;
  final String endStr;
  final int workoutsCount;
  final int completedSets;
  final int totalReps;
  final int dropSetsCount;
  final double trainingVolumeKg;
  final int loggedNutritionDays;
  final double avgDailyCalories;
  final double avgDailyProtein;
  final double avgDailyCarbs;
  final double avgDailyFats;
  final double avgWaterMl;
  final double? startWeightKg;
  final double? endWeightKg;
  final double? avgWeightKg;
}

class ExportRepository {
  ExportRepository(this._dbHelper, {this.customBaseDirPath});

  final DatabaseHelper _dbHelper;
  final String? customBaseDirPath;

  Future<Directory> _reportsDir() async {
    final base = customBaseDirPath != null
        ? Directory(customBaseDirPath!)
        : await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'reports'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  Future<PeriodSummaryData> computePeriodSummary(
    DateTime start,
    DateTime end,
  ) async {
    final db = await _dbHelper.database;
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    final sessions = await db.query(
      'workout_sessions',
      where:
          "workout_date >= ? AND workout_date <= ? AND status IN ('completed', 'partial')",
      whereArgs: [startStr, endStr],
    );

    final setAgg = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt,
             COALESCE(SUM(ws.reps), 0) AS reps_sum,
             COALESCE(SUM(COALESCE(ws.weight, 0) * COALESCE(ws.reps, 0)), 0) AS vol
      FROM workout_sets ws
      INNER JOIN session_exercises se ON se.id = ws.session_exercise_id
      INNER JOIN workout_sessions s ON s.id = se.session_id
      WHERE s.workout_date >= ? AND s.workout_date <= ? AND ws.is_completed = 1
      ''',
      [startStr, endStr],
    );

    final dropAgg = await db.rawQuery(
      '''
      SELECT COUNT(*) AS cnt
      FROM drop_sets ds
      INNER JOIN session_exercises se ON se.id = ds.session_exercise_id
      INNER JOIN workout_sessions s ON s.id = se.session_id
      WHERE s.workout_date >= ? AND s.workout_date <= ? AND ds.is_completed = 1
      ''',
      [startStr, endStr],
    );

    final nutAgg = await db.rawQuery(
      '''
      SELECT log_date,
             SUM(calories) AS cal,
             SUM(protein) AS pro,
             SUM(carbs) AS carb,
             SUM(fats) AS fat
      FROM food_logs
      WHERE log_date >= ? AND log_date <= ?
      GROUP BY log_date
      ''',
      [startStr, endStr],
    );

    final waterAgg = await db.rawQuery(
      '''
      SELECT log_date, SUM(amount_ml) AS wml
      FROM water_logs
      WHERE log_date >= ? AND log_date <= ?
      GROUP BY log_date
      ''',
      [startStr, endStr],
    );

    final weights = await db.query(
      'body_weight_logs',
      where: 'log_date >= ? AND log_date <= ?',
      whereArgs: [startStr, endStr],
      orderBy: 'log_date ASC, id ASC',
    );

    final loggedDays = nutAgg.length;
    final calSum = nutAgg.fold<double>(
      0,
      (s, r) => s + ((r['cal'] as num?)?.toDouble() ?? 0),
    );
    final proSum = nutAgg.fold<double>(
      0,
      (s, r) => s + ((r['pro'] as num?)?.toDouble() ?? 0),
    );
    final carbSum = nutAgg.fold<double>(
      0,
      (s, r) => s + ((r['carb'] as num?)?.toDouble() ?? 0),
    );
    final fatSum = nutAgg.fold<double>(
      0,
      (s, r) => s + ((r['fat'] as num?)?.toDouble() ?? 0),
    );
    final waterSum = waterAgg.fold<int>(
      0,
      (s, r) => s + ((r['wml'] as num?)?.toInt() ?? 0),
    );

    double? startW;
    double? endW;
    double? avgW;
    if (weights.isNotEmpty) {
      startW = (weights.first['weight_kg'] as num).toDouble();
      endW = (weights.last['weight_kg'] as num).toDouble();
      final totalW = weights.fold<double>(
        0,
        (s, r) => s + (r['weight_kg'] as num).toDouble(),
      );
      avgW = totalW / weights.length;
    }

    return PeriodSummaryData(
      startStr: startStr,
      endStr: endStr,
      workoutsCount: sessions.length,
      completedSets: (setAgg.first['cnt'] as num?)?.toInt() ?? 0,
      totalReps: (setAgg.first['reps_sum'] as num?)?.toInt() ?? 0,
      dropSetsCount: (dropAgg.first['cnt'] as num?)?.toInt() ?? 0,
      trainingVolumeKg: (setAgg.first['vol'] as num?)?.toDouble() ?? 0,
      loggedNutritionDays: loggedDays,
      avgDailyCalories: loggedDays > 0 ? calSum / loggedDays : 0,
      avgDailyProtein: loggedDays > 0 ? proSum / loggedDays : 0,
      avgDailyCarbs: loggedDays > 0 ? carbSum / loggedDays : 0,
      avgDailyFats: loggedDays > 0 ? fatSum / loggedDays : 0,
      avgWaterMl: waterAgg.isNotEmpty ? waterSum / waterAgg.length : 0,
      startWeightKg: startW,
      endWeightKg: endW,
      avgWeightKg: avgW,
    );
  }

  /// Generates a print-friendly A4 PDF report completely offline.
  Future<Uint8List> generatePdfBytes(ExportConfig config) async {
    final summary = await computePeriodSummary(
      config.startDate,
      config.endDate,
    );
    PeriodSummaryData? prevSummary;
    if (config.compareStartDate != null && config.compareEndDate != null) {
      prevSummary = await computePeriodSummary(
        config.compareStartDate!,
        config.compareEndDate!,
      );
    }

    final doc = pw.Document();
    final orange = PdfColor.fromHex('#FF7900');
    final green = PdfColor.fromHex('#22C55E');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (ctx) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'PPL Tracker · Page ${ctx.pageNumber} of ${ctx.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'PPL Tracker — Fitness Report',
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: orange,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    'Period: ${summary.startStr} to ${summary.endStr}',
                    style: const pw.TextStyle(fontSize: 11),
                  ),
                ],
              ),
              pw.Text(
                'Generated ${DateFormat('yyyy-MM-dd').format(DateTime.now())}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey700,
                ),
              ),
            ],
          ),
          pw.Divider(color: orange, thickness: 1.5),
          pw.SizedBox(height: 10),
          if (config.includeWorkouts) ...[
            pw.Text(
              'Workout Performance',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: orange),
              data: [
                ['Metric', 'Value'],
                ['Completed / Partial Workouts', '${summary.workoutsCount}'],
                ['Completed Working Sets', '${summary.completedSets}'],
                ['Total Repetitions', '${summary.totalReps}'],
                ['Drop Sets Completed', '${summary.dropSetsCount}'],
                [
                  'Training Volume',
                  '${summary.trainingVolumeKg.toStringAsFixed(0)} kg',
                ],
              ],
            ),
            pw.SizedBox(height: 14),
          ],
          if (config.includeNutrition) ...[
            pw.Text(
              'Nutrition & Hydration (${summary.loggedNutritionDays} logged days)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
              ),
              headerDecoration: pw.BoxDecoration(color: green),
              data: [
                ['Metric (Avg per Logged Day)', 'Value'],
                ['Daily Calories', '${summary.avgDailyCalories.round()} kcal'],
                ['Protein', '${summary.avgDailyProtein.toStringAsFixed(1)} g'],
                [
                  'Carbohydrates',
                  '${summary.avgDailyCarbs.toStringAsFixed(1)} g',
                ],
                ['Fats', '${summary.avgDailyFats.toStringAsFixed(1)} g'],
                ['Water Intake', '${summary.avgWaterMl.round()} ml'],
              ],
            ),
            pw.SizedBox(height: 14),
          ],
          if (config.includeBodyWeight) ...[
            pw.Text(
              'Body Weight Summary',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              data: [
                ['Metric', 'Value'],
                [
                  'Starting Weight',
                  summary.startWeightKg != null
                      ? '${summary.startWeightKg!.toStringAsFixed(1)} kg'
                      : 'N/A',
                ],
                [
                  'Ending Weight',
                  summary.endWeightKg != null
                      ? '${summary.endWeightKg!.toStringAsFixed(1)} kg'
                      : 'N/A',
                ],
                [
                  'Average Weight',
                  summary.avgWeightKg != null
                      ? '${summary.avgWeightKg!.toStringAsFixed(1)} kg'
                      : 'N/A',
                ],
              ],
            ),
            pw.SizedBox(height: 14),
          ],
          if (prevSummary != null) ...[
            pw.Text(
              'Period Comparison (${prevSummary.startStr}..${prevSummary.endStr} vs Current)',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              data: [
                ['Metric', 'Previous', 'Current'],
                [
                  'Workouts',
                  '${prevSummary.workoutsCount}',
                  '${summary.workoutsCount}',
                ],
                [
                  'Working Sets',
                  '${prevSummary.completedSets}',
                  '${summary.completedSets}',
                ],
                [
                  'Avg Daily Calories',
                  '${prevSummary.avgDailyCalories.round()} kcal',
                  '${summary.avgDailyCalories.round()} kcal',
                ],
                [
                  'Avg Daily Protein',
                  '${prevSummary.avgDailyProtein.toStringAsFixed(1)} g',
                  '${summary.avgDailyProtein.toStringAsFixed(1)} g',
                ],
                [
                  'Avg Body Weight',
                  prevSummary.avgWeightKg != null
                      ? '${prevSummary.avgWeightKg!.toStringAsFixed(1)} kg'
                      : 'N/A',
                  summary.avgWeightKg != null
                      ? '${summary.avgWeightKg!.toStringAsFixed(1)} kg'
                      : 'N/A',
                ],
              ],
            ),
          ],
        ],
      ),
    );

    return Uint8List.fromList(await doc.save());
  }

  /// Generates a multi-worksheet Excel (.xlsx) workbook completely offline.
  Future<Uint8List> generateExcelBytes(ExportConfig config) async {
    final db = await _dbHelper.database;
    final startStr = DateFormat('yyyy-MM-dd').format(config.startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(config.endDate);
    final summary = await computePeriodSummary(
      config.startDate,
      config.endDate,
    );

    final workbook = xl.Excel.createExcel();
    final overview = workbook['Overview'];
    workbook.setDefaultSheet('Overview');

    overview.appendRow([xl.TextCellValue('Metric'), xl.TextCellValue('Value')]);
    overview.appendRow([
      xl.TextCellValue('Period'),
      xl.TextCellValue('$startStr to $endStr'),
    ]);
    overview.appendRow([
      xl.TextCellValue('Workouts'),
      xl.IntCellValue(summary.workoutsCount),
    ]);
    overview.appendRow([
      xl.TextCellValue('Completed Sets'),
      xl.IntCellValue(summary.completedSets),
    ]);
    overview.appendRow([
      xl.TextCellValue('Total Reps'),
      xl.IntCellValue(summary.totalReps),
    ]);
    overview.appendRow([
      xl.TextCellValue('Drop Sets'),
      xl.IntCellValue(summary.dropSetsCount),
    ]);
    overview.appendRow([
      xl.TextCellValue('Training Volume (kg)'),
      xl.DoubleCellValue(summary.trainingVolumeKg),
    ]);
    overview.appendRow([
      xl.TextCellValue('Avg Daily Calories (logged days)'),
      xl.DoubleCellValue(summary.avgDailyCalories),
    ]);
    overview.appendRow([
      xl.TextCellValue('Avg Daily Protein (g)'),
      xl.DoubleCellValue(summary.avgDailyProtein),
    ]);

    // Remove default Sheet1 if present
    if (workbook.sheets.containsKey('Sheet1')) {
      workbook.delete('Sheet1');
    }

    if (config.includeWorkouts) {
      final wsSheet = workbook['Workout Sessions'];
      wsSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Template ID'),
        xl.TextCellValue('Status'),
        xl.TextCellValue('Notes'),
      ]);
      final sessions = await db.query(
        'workout_sessions',
        where: 'workout_date >= ? AND workout_date <= ?',
        whereArgs: [startStr, endStr],
        orderBy: 'workout_date DESC',
      );
      for (final s in sessions) {
        wsSheet.appendRow([
          xl.TextCellValue(s['workout_date'] as String),
          xl.IntCellValue(s['template_id'] as int),
          xl.TextCellValue(s['status'] as String),
          xl.TextCellValue((s['notes'] as String?) ?? ''),
        ]);
      }

      final setsSheet = workbook['Exercise Sets'];
      setsSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Exercise'),
        xl.TextCellValue('Set #'),
        xl.TextCellValue('Weight (kg)'),
        xl.TextCellValue('Reps'),
        xl.TextCellValue('Completed'),
      ]);
      final setRows = await db.rawQuery(
        '''
        SELECT s.workout_date, e.name AS ex_name, ws.set_number, ws.weight, ws.reps, ws.is_completed
        FROM workout_sets ws
        INNER JOIN session_exercises se ON se.id = ws.session_exercise_id
        INNER JOIN workout_sessions s ON s.id = se.session_id
        INNER JOIN exercises e ON e.id = se.exercise_id
        WHERE s.workout_date >= ? AND s.workout_date <= ?
        ORDER BY s.workout_date DESC, se.sort_order ASC, ws.set_number ASC
        ''',
        [startStr, endStr],
      );
      for (final r in setRows) {
        setsSheet.appendRow([
          xl.TextCellValue(r['workout_date'] as String),
          xl.TextCellValue(r['ex_name'] as String),
          xl.IntCellValue(r['set_number'] as int),
          xl.DoubleCellValue((r['weight'] as num?)?.toDouble() ?? 0),
          xl.IntCellValue((r['reps'] as num?)?.toInt() ?? 0),
          xl.IntCellValue((r['is_completed'] as num?)?.toInt() ?? 0),
        ]);
      }
    }

    if (config.includeNutrition) {
      final foodSheet = workbook['Food Logs'];
      foodSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Meal'),
        xl.TextCellValue('Food'),
        xl.TextCellValue('Quantity'),
        xl.TextCellValue('Unit'),
        xl.TextCellValue('Calories'),
        xl.TextCellValue('Protein (g)'),
        xl.TextCellValue('Carbs (g)'),
        xl.TextCellValue('Fats (g)'),
      ]);
      final fRows = await db.query(
        'food_logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [startStr, endStr],
        orderBy: 'log_date DESC, id ASC',
      );
      for (final r in fRows) {
        foodSheet.appendRow([
          xl.TextCellValue(r['log_date'] as String),
          xl.TextCellValue(r['meal_category_name'] as String),
          xl.TextCellValue(r['food_name'] as String),
          xl.DoubleCellValue((r['quantity'] as num).toDouble()),
          xl.TextCellValue(r['unit'] as String),
          xl.DoubleCellValue((r['calories'] as num).toDouble()),
          xl.DoubleCellValue((r['protein'] as num).toDouble()),
          xl.DoubleCellValue((r['carbs'] as num).toDouble()),
          xl.DoubleCellValue((r['fats'] as num).toDouble()),
        ]);
      }
    }

    if (config.includeBodyWeight) {
      final bwSheet = workbook['Body Weight'];
      bwSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Weight (kg)'),
        xl.TextCellValue('Notes'),
      ]);
      final wRows = await db.query(
        'body_weight_logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [startStr, endStr],
        orderBy: 'log_date DESC',
      );
      for (final r in wRows) {
        bwSheet.appendRow([
          xl.TextCellValue(r['log_date'] as String),
          xl.DoubleCellValue((r['weight_kg'] as num).toDouble()),
          xl.TextCellValue((r['notes'] as String?) ?? ''),
        ]);
      }
    }

    if (config.includeMeasurements) {
      final mSheet = workbook['Body Measurements'];
      mSheet.appendRow([
        xl.TextCellValue('Date'),
        xl.TextCellValue('Unit'),
        xl.TextCellValue('Chest'),
        xl.TextCellValue('Waist'),
        xl.TextCellValue('Shoulders'),
        xl.TextCellValue('L Biceps'),
        xl.TextCellValue('R Biceps'),
        xl.TextCellValue('Body Fat %'),
      ]);
      final mRows = await db.query(
        'body_measurement_logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [startStr, endStr],
        orderBy: 'log_date DESC',
      );
      for (final r in mRows) {
        mSheet.appendRow([
          xl.TextCellValue(r['log_date'] as String),
          xl.TextCellValue((r['unit'] as String?) ?? 'cm'),
          xl.DoubleCellValue((r['chest'] as num?)?.toDouble() ?? 0),
          xl.DoubleCellValue((r['waist'] as num?)?.toDouble() ?? 0),
          xl.DoubleCellValue((r['shoulders'] as num?)?.toDouble() ?? 0),
          xl.DoubleCellValue((r['left_biceps'] as num?)?.toDouble() ?? 0),
          xl.DoubleCellValue((r['right_biceps'] as num?)?.toDouble() ?? 0),
          xl.DoubleCellValue((r['body_fat_pct'] as num?)?.toDouble() ?? 0),
        ]);
      }
    }

    final encoded = workbook.encode();
    return Uint8List.fromList(encoded ?? const []);
  }

  /// Exports multiple CSVs bundled in a single offline ZIP.
  Future<Uint8List> generateCsvZipBytes(ExportConfig config) async {
    final db = await _dbHelper.database;
    final startStr = DateFormat('yyyy-MM-dd').format(config.startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(config.endDate);
    final archive = Archive();

    if (config.includeWorkouts) {
      final buf = StringBuffer(
        'date,exercise,set_number,weight_kg,reps,completed\n',
      );
      final rows = await db.rawQuery(
        '''
        SELECT s.workout_date, e.name AS ex_name, ws.set_number, ws.weight, ws.reps, ws.is_completed
        FROM workout_sets ws
        INNER JOIN session_exercises se ON se.id = ws.session_exercise_id
        INNER JOIN workout_sessions s ON s.id = se.session_id
        INNER JOIN exercises e ON e.id = se.exercise_id
        WHERE s.workout_date >= ? AND s.workout_date <= ?
        ORDER BY s.workout_date DESC
        ''',
        [startStr, endStr],
      );
      for (final r in rows) {
        buf.writeln(
          '${r['workout_date']},"${(r['ex_name'] as String).replaceAll('"', '""')}",${r['set_number']},${r['weight'] ?? ''},${r['reps'] ?? ''},${r['is_completed']}',
        );
      }
      final bytes = utf8.encode(buf.toString());
      archive.addFile(ArchiveFile('workout_sets.csv', bytes.length, bytes));
    }

    if (config.includeNutrition) {
      final buf = StringBuffer(
        'date,meal,food,quantity,unit,calories,protein,carbs,fats\n',
      );
      final rows = await db.query(
        'food_logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [startStr, endStr],
      );
      for (final r in rows) {
        buf.writeln(
          '${r['log_date']},"${r['meal_category_name']}","${(r['food_name'] as String).replaceAll('"', '""')}",${r['quantity']},${r['unit']},${r['calories']},${r['protein']},${r['carbs']},${r['fats']}',
        );
      }
      final bytes = utf8.encode(buf.toString());
      archive.addFile(ArchiveFile('food_logs.csv', bytes.length, bytes));
    }

    if (config.includeBodyWeight) {
      final buf = StringBuffer('date,weight_kg,notes\n');
      final rows = await db.query(
        'body_weight_logs',
        where: 'log_date >= ? AND log_date <= ?',
        whereArgs: [startStr, endStr],
      );
      for (final r in rows) {
        buf.writeln(
          '${r['log_date']},${r['weight_kg']},"${((r['notes'] as String?) ?? '').replaceAll('"', '""')}"',
        );
      }
      final bytes = utf8.encode(buf.toString());
      archive.addFile(ArchiveFile('body_weight.csv', bytes.length, bytes));
    }

    return Uint8List.fromList(ZipEncoder().encode(archive) ?? const []);
  }

  Future<File> saveReportToAppStorage({
    required String fileName,
    required String format,
    required String dateRangeLabel,
    required Uint8List bytes,
  }) async {
    final dir = await _reportsDir();
    final file = File(p.join(dir.path, fileName));
    await file.writeAsBytes(bytes, flush: true);

    final db = await _dbHelper.database;
    await db.insert('export_records', {
      'title': fileName,
      'format': format,
      'file_path': file.path,
      'date_range_label': dateRangeLabel,
      'created_at': DateTime.now().toIso8601String(),
    });
    return file;
  }
}
