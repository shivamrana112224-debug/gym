import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/export_repository.dart';

class CombinedReportCenterScreen extends ConsumerStatefulWidget {
  const CombinedReportCenterScreen({super.key});

  @override
  ConsumerState<CombinedReportCenterScreen> createState() =>
      _CombinedReportCenterScreenState();
}

class _CombinedReportCenterScreenState
    extends ConsumerState<CombinedReportCenterScreen> {
  String _preset = 'weekly'; // daily | weekly | monthly | yearly | custom
  late DateTime _start;
  late DateTime _end;
  late DateTime _prevStart;
  late DateTime _prevEnd;

  bool _includeWorkouts = true;
  bool _includeNutrition = true;
  bool _includeWeight = true;
  bool _includeMeasurements = true;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _applyPreset('weekly');
  }

  void _applyPreset(String p) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    setState(() {
      _preset = p;
      switch (p) {
        case 'daily':
          _start = today;
          _end = today;
          _prevStart = today.subtract(const Duration(days: 1));
          _prevEnd = _prevStart;
          break;
        case 'monthly':
          _start = DateTime(today.year, today.month, 1);
          _end = today;
          final prevMonth = DateTime(today.year, today.month - 1, 1);
          _prevStart = prevMonth;
          _prevEnd = DateTime(today.year, today.month, 0);
          break;
        case 'yearly':
          _start = DateTime(today.year, 1, 1);
          _end = today;
          _prevStart = DateTime(today.year - 1, 1, 1);
          _prevEnd = DateTime(today.year - 1, 12, 31);
          break;
        case 'weekly':
        default:
          _start = today.subtract(const Duration(days: 6));
          _end = today;
          _prevEnd = _start.subtract(const Duration(days: 1));
          _prevStart = _prevEnd.subtract(const Duration(days: 6));
          break;
      }
    });
  }

  Future<void> _pickCustomRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDateRange: DateTimeRange(start: _start, end: _end),
    );
    if (picked == null) return;
    final span = picked.end.difference(picked.start).inDays + 1;
    setState(() {
      _preset = 'custom';
      _start = picked.start;
      _end = picked.end;
      _prevEnd = picked.start.subtract(const Duration(days: 1));
      _prevStart = _prevEnd.subtract(Duration(days: span - 1));
    });
  }

  ExportConfig get _config => ExportConfig(
    startDate: _start,
    endDate: _end,
    compareStartDate: _prevStart,
    compareEndDate: _prevEnd,
    includeWorkouts: _includeWorkouts,
    includeNutrition: _includeNutrition,
    includeBodyWeight: _includeWeight,
    includeMeasurements: _includeMeasurements,
  );

  Future<void> _previewAndSharePdf() async {
    setState(() => _exporting = true);
    try {
      final repo = ref.read(exportRepositoryProvider);
      final bytes = await repo.generatePdfBytes(_config);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(title: const Text('PDF Report Preview')),
            body: PdfPreview(
              build: (_) async => bytes,
              allowPrinting: true,
              allowSharing: true,
              canChangePageFormat: false,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportFile(String format) async {
    setState(() => _exporting = true);
    try {
      final repo = ref.read(exportRepositoryProvider);
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final rangeLabel =
          '${DateFormat('yyyy-MM-dd').format(_start)}..${DateFormat('yyyy-MM-dd').format(_end)}';

      final bytes = format == 'xlsx'
          ? await repo.generateExcelBytes(_config)
          : await repo.generateCsvZipBytes(_config);
      final ext = format == 'xlsx' ? 'xlsx' : 'zip';
      final file = await repo.saveReportToAppStorage(
        fileName: 'ppl_fitness_report_$stamp.$ext',
        format: ext,
        dateRangeLabel: rangeLabel,
        bytes: bytes,
      );

      if (!mounted) return;
      await Share.shareXFiles([XFile(file.path)], text: 'PPL Tracker Report');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(exportRepositoryProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Combined Reports & Export')),
      body: SafeArea(
        child: FutureBuilder<(PeriodSummaryData, PeriodSummaryData)>(
          future: Future.wait([
            repo.computePeriodSummary(_start, _end),
            repo.computePeriodSummary(_prevStart, _prevEnd),
          ]).then((res) => (res[0], res[1])),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final cur = snap.data!.$1;
            final prev = snap.data!.$2;

            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final p in [
                        ('daily', 'Daily'),
                        ('weekly', 'Weekly'),
                        ('monthly', 'Monthly'),
                        ('yearly', 'Yearly'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(p.$2),
                            selected: _preset == p.$1,
                            selectedColor: AppColors.primaryOrange,
                            onSelected: (_) => _applyPreset(p.$1),
                          ),
                        ),
                      ActionChip(
                        label: const Text('Custom Range'),
                        onPressed: _pickCustomRange,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Comparison: ${prev.startStr}..${prev.endStr} → ${cur.startStr}..${cur.endStr}',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _cmpRow(
                        'Workouts',
                        '${prev.workoutsCount}',
                        '${cur.workoutsCount}',
                      ),
                      _cmpRow(
                        'Working Sets',
                        '${prev.completedSets}',
                        '${cur.completedSets}',
                      ),
                      _cmpRow(
                        'Training Volume',
                        '${prev.trainingVolumeKg.round()} kg',
                        '${cur.trainingVolumeKg.round()} kg',
                      ),
                      _cmpRow(
                        'Avg Daily Calories',
                        '${prev.avgDailyCalories.round()} kcal',
                        '${cur.avgDailyCalories.round()} kcal',
                      ),
                      _cmpRow(
                        'Avg Daily Protein',
                        '${prev.avgDailyProtein.toStringAsFixed(1)} g',
                        '${cur.avgDailyProtein.toStringAsFixed(1)} g',
                      ),
                      _cmpRow(
                        'Avg Body Weight',
                        prev.avgWeightKg != null
                            ? '${prev.avgWeightKg!.toStringAsFixed(1)} kg'
                            : '—',
                        cur.avgWeightKg != null
                            ? '${cur.avgWeightKg!.toStringAsFixed(1)} kg'
                            : '—',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Export Configuration (Private Media Excluded by Default)',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Workout Performance'),
                        value: _includeWorkouts,
                        onChanged: (v) => setState(() => _includeWorkouts = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Nutrition & Hydration'),
                        value: _includeNutrition,
                        onChanged: (v) => setState(() => _includeNutrition = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Body Weight'),
                        value: _includeWeight,
                        onChanged: (v) => setState(() => _includeWeight = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Body Measurements'),
                        value: _includeMeasurements,
                        onChanged: (v) =>
                            setState(() => _includeMeasurements = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _exporting ? null : _previewAndSharePdf,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    label: const Text('Preview & Export PDF Report'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _exporting
                              ? null
                              : () => _exportFile('xlsx'),
                          icon: const Icon(Icons.table_view_outlined, size: 18),
                          label: const Text('Excel (.xlsx)'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          onPressed: _exporting
                              ? null
                              : () => _exportFile('zip'),
                          icon: const Icon(Icons.folder_zip_outlined, size: 18),
                          label: const Text('CSV Bundle (.zip)'),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cmpRow(String label, String prevVal, String curVal) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              prevVal,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 6),
            child: Icon(
              Icons.arrow_forward,
              size: 13,
              color: AppColors.primaryOrange,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              curVal,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
