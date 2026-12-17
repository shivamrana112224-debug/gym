import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../data/models/body_measurement_part.dart';
import '../../data/repositories/body_progress_repository.dart';
import '../physique/physique_journal_view.dart';
import '../settings/settings_screen.dart';
import 'widgets/body_entry_sheets.dart';
import 'widgets/interactive_body_model.dart';

class BodyScreen extends ConsumerStatefulWidget {
  const BodyScreen({super.key});

  @override
  ConsumerState<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends ConsumerState<BodyScreen> {
  bool _isFrontView = true;
  String? _selectedPartKey;
  bool _showAllSymmetry = false;
  String _recordsFilter = 'all'; // 'all' | 'weight' | 'measurements' | 'fat'
  bool _recordsCalendarMode = false;
  DateTime _recordsMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime? _recordsSelectedDate;

  @override
  Widget build(BuildContext context) {
    final subTab = ref.watch(bodySubTabIndexProvider);
    final weightAsync = ref.watch(bodyWeightLogsProvider);
    final recordsAsync = ref.watch(bodyMeasurementRecordsProvider);
    final settingsAsync = ref.watch(bodySettingsProvider);
    final physiqueAsync = ref.watch(physiqueEntriesProvider);

    final settings = settingsAsync.valueOrNull ?? const <String, String>{};
    final unit = (settings['measurement_unit'] == 'in') ? 'in' : 'cm';
    final weightUnit = (settings['body_weight_unit'] == 'lbs') ? 'lbs' : 'kg';
    final heightStr = settings['user_height_cm'] ?? '';
    final targetWeightStr = settings['target_weight_kg'] ?? '';
    final heightCm = double.tryParse(heightStr);

    final weightLogs = weightAsync.valueOrNull ?? [];
    final records = recordsAsync.valueOrNull ?? [];
    final physiqueEntries = physiqueAsync.valueOrNull ?? [];

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'My Body',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Track your physical transformation.',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppIconButton(
                        tooltip: 'Settings & Backup',
                        icon: Icons.settings_outlined,
                        color: AppColors.primaryText,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  PremiumSegmentedControl<int>(
                    selectedValue: subTab,
                    options: const [
                      SegmentOption(value: 0, label: 'Measurements'),
                      SegmentOption(value: 1, label: 'Physique'),
                      SegmentOption(value: 2, label: 'Records'),
                    ],
                    onChanged: (val) =>
                        ref.read(bodySubTabIndexProvider.notifier).state = val,
                  ),
                ],
              ),
            ),

            // Sub-tab Content
            Expanded(
              child: AnimatedSwitcher(
                duration: AppMotion.effective(
                  context,
                  AppMotion.smallTransition,
                ),
                child: subTab == 0
                    ? KeyedSubtree(
                        key: const ValueKey('body_measurements'),
                        child: _buildMeasurementsTab(
                          context: context,
                          unit: unit,
                          weightUnit: weightUnit,
                          heightCm: heightCm,
                          heightStr: heightStr,
                          targetWeightStr: targetWeightStr,
                          weightLogs: weightLogs,
                          records: records,
                        ),
                      )
                    : subTab == 1
                    ? const KeyedSubtree(
                        key: ValueKey('body_physique'),
                        child: PhysiqueJournalView(),
                      )
                    : KeyedSubtree(
                        key: const ValueKey('body_records'),
                        child: _buildRecordsTab(
                          context: context,
                          unit: unit,
                          weightUnit: weightUnit,
                          weightLogs: weightLogs,
                          records: records,
                          physiqueEntries: physiqueEntries,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementsTab({
    required BuildContext context,
    required String unit,
    required String weightUnit,
    required double? heightCm,
    required String heightStr,
    required String targetWeightStr,
    required List<BodyWeightLog> weightLogs,
    required List<BodyMeasurementRecord> records,
  }) {
    final latestByPart = BodyProgressRepository.latestByPart(records);
    final latestWeightKg = weightLogs.isNotEmpty
        ? weightLogs.first.weightKg
        : null;
    final bodyFatRec = latestByPart['body_fat_pct'];
    final bmi = (heightCm != null && heightCm > 0 && latestWeightKg != null)
        ? latestWeightKg / math.pow(heightCm / 100.0, 2)
        : null;
    final symmetry = BodyProgressRepository.computeSymmetry(records);
    final shownSymmetry = _showAllSymmetry
        ? symmetry
        : symmetry.take(3).toList();

    return ListView(
      key: const PageStorageKey<String>('body_measurements_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 24),
      children: [
        // Front / Back View + Unit Toggle
        Row(
          children: [
            Expanded(
              child: PremiumSegmentedControl<bool>(
                height: 38,
                selectedValue: _isFrontView,
                options: const [
                  SegmentOption(value: true, label: 'Front View'),
                  SegmentOption(value: false, label: 'Back View'),
                ],
                onChanged: (v) => setState(() => _isFrontView = v),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () async {
                final next = unit == 'cm' ? 'in' : 'cm';
                await ref
                    .read(bodyProgressRepositoryProvider)
                    .saveBodySetting('measurement_unit', next);
                ref.read(bodyDataVersionProvider.notifier).state++;
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: Center(
                  child: Text(
                    unit.toUpperCase(),
                    style: const TextStyle(
                      color: AppColors.primaryOrange,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Interactive Anatomical Model + Digital Weighing Scale
        InteractiveBodyModel(
          isFrontView: _isFrontView,
          unit: unit,
          latestByPart: latestByPart,
          latestWeightKg: latestWeightKg,
          weightUnit: weightUnit,
          selectedPartKey: _selectedPartKey,
          onTapPart: (part) async {
            setState(() => _selectedPartKey = part.key);
            await showBodyPartEntrySheet(
              context: context,
              ref: ref,
              part: part,
              allRecords: records,
              preferredUnit: unit,
            );
          },
          onTapScale: () => showLogBodyWeightSheet(
            context: context,
            ref: ref,
            weightLogs: weightLogs,
            preferredWeightUnit: weightUnit,
          ),
        ),
        const SizedBox(height: 10),

        // Height / Body Fat % / BMI Card Strip
        Row(
          children: [
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.height_rounded,
                label: 'Height',
                value: heightCm != null
                    ? '${heightCm.toStringAsFixed(1)} cm'
                    : 'Not set',
                onTap: () => showHeightAndTargetSheet(
                  context: context,
                  ref: ref,
                  currentHeightCm: heightStr,
                  currentTargetKg: targetWeightStr,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.percent_rounded,
                label: 'Body Fat',
                value: bodyFatRec != null
                    ? '${bodyFatRec.valueCm.toStringAsFixed(1)} %'
                    : '—',
                onTap: () {
                  final part = BodyPartsCatalog.byKey['body_fat_pct']!;
                  showBodyPartEntrySheet(
                    context: context,
                    ref: ref,
                    part: part,
                    allRecords: records,
                    preferredUnit: unit,
                  );
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _BodyMetricTile(
                icon: Icons.calculate_outlined,
                label: 'BMI',
                value: bmi != null ? bmi.toStringAsFixed(1) : '—',
                onTap: () => showHeightAndTargetSheet(
                  context: context,
                  ref: ref,
                  currentHeightCm: heightStr,
                  currentTargetKg: targetWeightStr,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Record All Measurements CTA
        PrimaryBlueButton(
          label: 'Record Measurements',
          icon: Icons.add_rounded,
          height: 48,
          onPressed: () => showRecordAllMeasurementsSheet(
            context: context,
            ref: ref,
            preferredUnit: unit,
          ),
        ),
        const SizedBox(height: 18),

        // Body Symmetry Section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Body Symmetry',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (symmetry.length > 3)
              TextButton(
                onPressed: () =>
                    setState(() => _showAllSymmetry = !_showAllSymmetry),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: AppColors.primaryOrange,
                ),
                child: Text(
                  _showAllSymmetry ? 'Show Less' : 'View All ->',
                  style: const TextStyle(fontSize: 12.5),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (symmetry.isEmpty)
          const AppEmptyState(
            icon: Icons.compare_arrows_rounded,
            title: 'No Left vs Right comparisons yet',
            subtitle:
                'Log both left and right measurements (e.g. L. Biceps and R. Biceps) to compare side-by-side symmetry.',
          )
        else
          ...shownSymmetry.map(
            (s) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _SymmetryCard(comparison: s, unit: unit),
            ),
          ),
      ],
    );
  }

  Widget _buildRecordsTab({
    required BuildContext context,
    required String unit,
    required String weightUnit,
    required List<BodyWeightLog> weightLogs,
    required List<BodyMeasurementRecord> records,
    required List<dynamic> physiqueEntries,
  }) {
    int photoCount = 0;
    int videoCount = 0;
    for (final e in physiqueEntries) {
      for (final m in (e.media as List<dynamic>)) {
        if (m.isVideo == true) {
          videoCount++;
        } else {
          photoCount++;
        }
      }
    }

    // Build combined timeline items
    final items = <_RecordTimelineItem>[];
    if (_recordsFilter == 'all' || _recordsFilter == 'weight') {
      for (final w in weightLogs) {
        final v = weightUnit == 'lbs' ? w.weightKg * 2.20462262 : w.weightKg;
        items.add(
          _RecordTimelineItem(
            dateYmd: w.logDate,
            title: 'Body Weight',
            subtitle:
                '${v.toStringAsFixed(2)} $weightUnit'
                '${w.notes.isNotEmpty ? ' · ${w.notes}' : ''}',
            icon: Icons.monitor_weight_outlined,
            accent: AppColors.primaryOrange,
            weightLog: w,
          ),
        );
      }
    }
    if (_recordsFilter == 'all' ||
        _recordsFilter == 'measurements' ||
        _recordsFilter == 'fat') {
      for (final r in records) {
        final isFat = r.partKey == 'body_fat_pct';
        if (_recordsFilter == 'fat' && !isFat) continue;
        if (_recordsFilter == 'measurements' && isFat) continue;
        final part = BodyPartsCatalog.byKey[r.partKey];
        items.add(
          _RecordTimelineItem(
            dateYmd: r.dateYmd,
            title: part?.fullName ?? r.partKey,
            subtitle:
                '${formatDisplayMeasurement(r.valueCm, unit, isPct: isFat)}'
                '${r.condition != 'none' ? ' (${r.condition})' : ''}'
                '${r.notes.isNotEmpty ? ' · ${r.notes}' : ''}',
            icon: isFat ? Icons.percent_rounded : Icons.straighten_rounded,
            accent: isFat ? AppColors.purpleAccent : AppColors.secondaryOrange,
            measurementRecord: r,
            part: part,
          ),
        );
      }
    }
    items.sort((a, b) => b.dateYmd.compareTo(a.dateYmd));

    final filteredItems = _recordsCalendarMode && _recordsSelectedDate != null
        ? items
              .where(
                (i) =>
                    i.dateYmd ==
                    DateFormat('yyyy-MM-dd').format(_recordsSelectedDate!),
              )
              .toList()
        : items;

    final recordedDates = items.map((e) => e.dateYmd).toSet();

    return ListView(
      key: const PageStorageKey<String>('body_records_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        // 4-stat summary row
        Row(
          children: [
            _recordStatTile(
              Icons.monitor_weight_outlined,
              '${weightLogs.length}',
              'Weight',
            ),
            const SizedBox(width: 6),
            _recordStatTile(
              Icons.straighten_rounded,
              '${records.length}',
              'Measures',
            ),
            const SizedBox(width: 6),
            _recordStatTile(
              Icons.photo_library_outlined,
              '$photoCount',
              'Photos',
            ),
            const SizedBox(width: 6),
            _recordStatTile(Icons.videocam_outlined, '$videoCount', 'Videos'),
          ],
        ),
        const SizedBox(height: 14),

        Row(
          children: [
            const Expanded(
              child: Text(
                'History',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _recordsFilter,
                  isDense: true,
                  dropdownColor: AppColors.cardBackground,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'all', child: Text('All Records')),
                    DropdownMenuItem(
                      value: 'weight',
                      child: Text('Body Weight'),
                    ),
                    DropdownMenuItem(
                      value: 'measurements',
                      child: Text('Measurements'),
                    ),
                    DropdownMenuItem(value: 'fat', child: Text('Body Fat %')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _recordsFilter = v);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () =>
                  setState(() => _recordsCalendarMode = !_recordsCalendarMode),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _recordsCalendarMode
                      ? AppColors.primaryOrange
                      : AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _recordsCalendarMode
                        ? AppColors.primaryOrange
                        : AppColors.border,
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.calendar_month_outlined,
                  size: 18,
                  color: _recordsCalendarMode
                      ? Colors.white
                      : AppColors.primaryOrange,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        if (_recordsCalendarMode) ...[
          _buildRecordsMiniCalendar(recordedDates),
          const SizedBox(height: 12),
        ],

        if (filteredItems.isEmpty)
          const AppEmptyState(
            icon: Icons.history_rounded,
            title: 'No body records yet',
            subtitle:
                'Tap the weighing scale or any body part on the Measurements tab to log your first entry.',
          )
        else
          ...filteredItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _RecordTimelineRow(
                item: item,
                onEdit: () {
                  if (item.weightLog != null) {
                    showLogBodyWeightSheet(
                      context: context,
                      ref: ref,
                      weightLogs: weightLogs,
                      preferredWeightUnit: weightUnit,
                      editingLog: item.weightLog,
                    );
                  } else if (item.measurementRecord != null &&
                      item.part != null) {
                    showBodyPartEntrySheet(
                      context: context,
                      ref: ref,
                      part: item.part!,
                      allRecords: records,
                      preferredUnit: unit,
                      editingRecord: item.measurementRecord,
                    );
                  }
                },
                onDelete: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete Record?'),
                      content: Text(
                        'Delete ${item.title} (${formatShortDateYmd(item.dateYmd)})?',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Delete'),
                        ),
                      ],
                    ),
                  );
                  if (ok != true) return;
                  final repo = ref.read(bodyProgressRepositoryProvider);
                  if (item.weightLog?.id != null) {
                    await repo.deleteWeightLog(item.weightLog!.id!);
                  } else if (item.measurementRecord?.id != null) {
                    await repo.deleteMeasurementRecord(
                      item.measurementRecord!.id!,
                    );
                  }
                  ref.read(bodyDataVersionProvider.notifier).state++;
                },
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildRecordsMiniCalendar(Set<String> recordedDates) {
    final first = DateTime(_recordsMonth.year, _recordsMonth.month, 1);
    final daysInMonth = DateTime(
      _recordsMonth.year,
      _recordsMonth.month + 1,
      0,
    ).day;
    final leading = first.weekday - 1;

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() {
                  _recordsMonth = DateTime(
                    _recordsMonth.year,
                    _recordsMonth.month - 1,
                  );
                }),
              ),
              Text(
                DateFormat('MMMM yyyy').format(_recordsMonth),
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(() {
                  _recordsMonth = DateTime(
                    _recordsMonth.year,
                    _recordsMonth.month + 1,
                  );
                }),
              ),
            ],
          ),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: leading + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              childAspectRatio: 1.2,
            ),
            itemBuilder: (_, idx) {
              if (idx < leading) return const SizedBox.shrink();
              final day = idx - leading + 1;
              final dt = DateTime(_recordsMonth.year, _recordsMonth.month, day);
              final ymd = DateFormat('yyyy-MM-dd').format(dt);
              final hasData = recordedDates.contains(ymd);
              final isSel =
                  _recordsSelectedDate != null &&
                  DateFormat('yyyy-MM-dd').format(_recordsSelectedDate!) == ymd;
              return GestureDetector(
                onTap: () =>
                    setState(() => _recordsSelectedDate = isSel ? null : dt),
                child: Container(
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: isSel ? AppColors.primaryOrange : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$day',
                        style: TextStyle(
                          color: isSel
                              ? Colors.white
                              : (hasData
                                    ? AppColors.primaryText
                                    : AppColors.secondaryText),
                          fontSize: 12,
                          fontWeight: isSel || hasData
                              ? FontWeight.w700
                              : FontWeight.w400,
                        ),
                      ),
                      if (hasData)
                        Container(
                          width: 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: isSel
                                ? Colors.white
                                : AppColors.primaryOrange,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _recordStatTile(IconData icon, String val, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: AppColors.primaryOrange),
            const SizedBox(height: 4),
            Text(
              val,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BodyMetricTile extends StatelessWidget {
  const _BodyMetricTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.primaryOrange),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 10.5,
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SymmetryCard extends StatelessWidget {
  const _SymmetryCard({required this.comparison, required this.unit});

  final SymmetryComparison comparison;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final maxVal = math.max(comparison.leftCm, comparison.rightCm);
    final leftRatio = maxVal > 0 ? comparison.leftCm / maxVal : 0.0;
    final rightRatio = maxVal > 0 ? comparison.rightCm / maxVal : 0.0;
    final diffDisplay = unit == 'in'
        ? (comparison.absDiffCm / 2.54).toStringAsFixed(2)
        : comparison.absDiffCm.toStringAsFixed(1);

    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                comparison.title,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '$diffDisplay $unit diff (${comparison.pctDiff.toStringAsFixed(1)}%)',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (!comparison.sameDate)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                'L: ${formatShortDateYmd(comparison.leftDate)} · R: ${formatShortDateYmd(comparison.rightDate)}',
                style: const TextStyle(
                  color: AppColors.mutedText,
                  fontSize: 10.5,
                ),
              ),
            ),
          const SizedBox(height: 8),
          _barRow(
            'L',
            leftRatio,
            formatDisplayMeasurement(comparison.leftCm, unit),
            AppColors.info,
          ),
          const SizedBox(height: 6),
          _barRow(
            'R',
            rightRatio,
            formatDisplayMeasurement(comparison.rightCm, unit),
            AppColors.primaryOrange,
          ),
        ],
      ),
    );
  }

  Widget _barRow(String side, double ratio, String text, Color color) {
    return Row(
      children: [
        SizedBox(
          width: 18,
          child: Text(
            side,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 7,
              backgroundColor: AppColors.elevatedSurface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 58,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _RecordTimelineItem {
  const _RecordTimelineItem({
    required this.dateYmd,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
    this.weightLog,
    this.measurementRecord,
    this.part,
  });

  final String dateYmd;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
  final BodyWeightLog? weightLog;
  final BodyMeasurementRecord? measurementRecord;
  final BodyPartDefinition? part;
}

class _RecordTimelineRow extends StatelessWidget {
  const _RecordTimelineRow({
    required this.item,
    required this.onEdit,
    required this.onDelete,
  });

  final _RecordTimelineItem item;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final dt = DateTime.tryParse(item.dateYmd);
    final monthStr = dt != null ? DateFormat('MMM').format(dt) : '';
    final dayStr = dt != null ? DateFormat('dd').format(dt) : '';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Column(
              children: [
                Text(
                  monthStr,
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  dayStr,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: item.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(item.icon, size: 17, color: item.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  item.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.edit_outlined,
              size: 17,
              color: AppColors.secondaryText,
            ),
            onPressed: onEdit,
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.delete_outline,
              size: 17,
              color: AppColors.error,
            ),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}
