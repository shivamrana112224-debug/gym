import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../../data/models/body_measurement_part.dart';
import '../../../data/models/nutrition_models.dart';
import '../../../data/models/physique_models.dart';
import '../../../data/repositories/body_progress_repository.dart';
import '../../../data/repositories/nutrition_repository.dart';
import '../../physique/physique_compare_screen.dart';

/// Read-only Nutrition Analytics section driven by [startDate]..[endDate].
class UnifiedNutritionAnalyticsSection extends ConsumerWidget {
  const UnifiedNutritionAnalyticsSection({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startYmd = DateFormat('yyyy-MM-dd').format(startDate);
    final endYmd = DateFormat('yyyy-MM-dd').format(endDate);
    final statsAsync = ref.watch(
      nutritionPeriodStatsProvider((startYmd, endYmd)),
    );
    final goalAsync = ref.watch(dailyNutritionSummaryProvider);
    final calTarget = goalAsync.valueOrNull?.goal.caloriesTarget ?? 2400;

    final stats = statsAsync.valueOrNull;
    if (stats == null || stats.loggedDaysCount == 0) {
      return const AppEmptyState(
        icon: Icons.restaurant_outlined,
        title: 'No nutrition data in this period',
        subtitle:
            'Log meals, macros, or water in the Nutrition tab to see averages and trends here.',
      );
    }

    final count = stats.loggedDaysCount;
    final adherentDays = stats.dailySeries.where((d) {
      if (calTarget <= 0) return false;
      final ratio = d.calories / calTarget;
      return ratio >= 0.85 && ratio <= 1.15;
    }).length;
    final adherencePct = ((adherentDays / count) * 100).round();

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '$count logged day${count == 1 ? '' : 's'} of ${stats.totalDaysInRange}',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'Adherence: $adherencePct%',
                style: const TextStyle(
                  color: AppColors.primaryOrange,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _miniMetric(
                'Avg Calories',
                '${stats.avgCaloriesPerLoggedDay.round()} kcal',
                AppColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Avg Water',
                '${stats.avgWaterMlPerLoggedDay.round()} ml',
                AppColors.water,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _miniMetric(
                'Protein',
                '${stats.avgProteinPerLoggedDay.round()} g',
                AppColors.protein,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Carbs',
                '${stats.avgCarbsPerLoggedDay.round()} g',
                AppColors.carbs,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Fats',
                '${stats.avgFatsPerLoggedDay.round()} g',
                AppColors.fats,
              ),
            ],
          ),
          if (stats.dailySeries.length >= 2) ...[
            const SizedBox(height: 14),
            const Text(
              'Calorie Trend',
              style: TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 130,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: AppColors.border, strokeWidth: 0.7),
                  ),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: AppColors.primaryOrange,
                      barWidth: 2.5,
                      spots: List.generate(
                        stats.dailySeries.length,
                        (i) =>
                            FlSpot(i.toDouble(), stats.dailySeries[i].calories),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Read-only Body Weight Analytics section driven by [startDate]..[endDate].
class UnifiedBodyWeightAnalyticsSection extends ConsumerWidget {
  const UnifiedBodyWeightAnalyticsSection({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logsAsync = ref.watch(bodyWeightLogsProvider);
    final settingsAsync = ref.watch(bodySettingsProvider);
    final settings = settingsAsync.valueOrNull ?? const <String, String>{};
    final unit = (settings['body_weight_unit'] == 'lbs') ? 'lbs' : 'kg';
    final targetKg = double.tryParse(settings['target_weight_kg'] ?? '');

    final startYmd = DateFormat('yyyy-MM-dd').format(startDate);
    final endYmd = DateFormat('yyyy-MM-dd').format(endDate);

    final all = logsAsync.valueOrNull ?? [];
    final inRange = all
        .where(
          (w) =>
              w.logDate.compareTo(startYmd) >= 0 &&
              w.logDate.compareTo(endYmd) <= 0,
        )
        .toList();

    if (inRange.isEmpty) {
      return const AppEmptyState(
        icon: Icons.monitor_weight_outlined,
        title: 'No weight entries in this period',
        subtitle:
            'Tap the weighing scale in the Body tab to record your body weight.',
      );
    }

    final chrono = [...inRange]..sort((a, b) => a.logDate.compareTo(b.logDate));
    double conv(double kg) => unit == 'lbs' ? kg * 2.20462262 : kg;

    final startKg = chrono.first.weightKg;
    final latestKg = chrono.last.weightKg;
    final avgKg =
        chrono.fold<double>(0, (s, w) => s + w.weightKg) / chrono.length;
    final changeKg = latestKg - startKg;
    final minKg = chrono.map((e) => e.weightKg).reduce((a, b) => a < b ? a : b);
    final maxKg = chrono.map((e) => e.weightKg).reduce((a, b) => a > b ? a : b);

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _miniMetric(
                'Start',
                '${conv(startKg).toStringAsFixed(1)} $unit',
                AppColors.secondaryText,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Latest',
                '${conv(latestKg).toStringAsFixed(1)} $unit',
                AppColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Change',
                '${changeKg >= 0 ? '+' : ''}${conv(changeKg).toStringAsFixed(1)} $unit',
                AppColors.primaryText,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _miniMetric(
                'Average',
                '${conv(avgKg).toStringAsFixed(1)} $unit',
                AppColors.info,
              ),
              const SizedBox(width: 8),
              _miniMetric(
                'Low / High',
                '${conv(minKg).toStringAsFixed(1)} / ${conv(maxKg).toStringAsFixed(1)}',
                AppColors.secondaryText,
              ),
            ],
          ),
          if (targetKg != null && targetKg > 0) ...[
            const SizedBox(height: 10),
            Text(
              'Goal: ${conv(targetKg).toStringAsFixed(1)} $unit (${conv(latestKg - targetKg) >= 0 ? '+' : ''}${conv(latestKg - targetKg).toStringAsFixed(1)} $unit from target)',
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (chrono.length >= 2) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: AppColors.border, strokeWidth: 0.7),
                  ),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineBarsData: [
                    LineChartBarData(
                      isCurved: true,
                      color: AppColors.primaryOrange,
                      barWidth: 2.5,
                      spots: List.generate(
                        chrono.length,
                        (i) => FlSpot(i.toDouble(), conv(chrono[i].weightKg)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Read-only Body Measurement Analytics section driven by [startDate]..[endDate].
class UnifiedBodyMeasurementsAnalyticsSection extends ConsumerStatefulWidget {
  const UnifiedBodyMeasurementsAnalyticsSection({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;

  @override
  ConsumerState<UnifiedBodyMeasurementsAnalyticsSection> createState() =>
      _UnifiedBodyMeasurementsAnalyticsSectionState();
}

class _UnifiedBodyMeasurementsAnalyticsSectionState
    extends ConsumerState<UnifiedBodyMeasurementsAnalyticsSection> {
  String? _expandedPartKey;

  @override
  Widget build(BuildContext context) {
    final recordsAsync = ref.watch(bodyMeasurementRecordsProvider);
    final settingsAsync = ref.watch(bodySettingsProvider);
    final unit = (settingsAsync.valueOrNull?['measurement_unit'] == 'in')
        ? 'in'
        : 'cm';

    final startYmd = DateFormat('yyyy-MM-dd').format(widget.startDate);
    final endYmd = DateFormat('yyyy-MM-dd').format(widget.endDate);

    final all = recordsAsync.valueOrNull ?? [];
    final inRange = all
        .where(
          (r) =>
              r.dateYmd.compareTo(startYmd) >= 0 &&
              r.dateYmd.compareTo(endYmd) <= 0,
        )
        .toList();

    if (inRange.isEmpty) {
      return const AppEmptyState(
        icon: Icons.straighten_rounded,
        title: 'No body measurements in this period',
        subtitle:
            'Tap any body part on the interactive model in the Body tab to track circumference trends.',
      );
    }

    // Group chronologically by partKey
    final byPart = <String, List<BodyMeasurementRecord>>{};
    for (final r in inRange) {
      byPart.putIfAbsent(r.partKey, () => []).add(r);
    }
    for (final list in byPart.values) {
      list.sort((a, b) => a.recordedAt.compareTo(b.recordedAt));
    }

    return Column(
      children: byPart.entries.map((entry) {
        final part = BodyPartsCatalog.byKey[entry.key];
        final list = entry.value;
        final first = list.first;
        final last = list.last;
        final diffCm = last.valueCm - first.valueCm;
        final isPct = part?.isPercentage ?? false;
        double conv(double cm) => (isPct || unit == 'cm') ? cm : cm / 2.54;
        final suffix = isPct ? '%' : unit;
        final isExpanded = _expandedPartKey == entry.key;

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                InkWell(
                  onTap: () => setState(
                    () => _expandedPartKey = isExpanded ? null : entry.key,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              part?.fullName ?? entry.key,
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Start: ${conv(first.valueCm).toStringAsFixed(1)} $suffix · Latest: ${conv(last.valueCm).toStringAsFixed(1)} $suffix',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${diffCm >= 0 ? '+' : ''}${conv(diffCm).toStringAsFixed(1)} $suffix',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        isExpanded
                            ? Icons.expand_less_rounded
                            : Icons.expand_more_rounded,
                        color: AppColors.secondaryText,
                      ),
                    ],
                  ),
                ),
                if (isExpanded && list.length >= 2) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 120,
                    child: LineChart(
                      LineChartData(
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: AppColors.border,
                            strokeWidth: 0.7,
                          ),
                        ),
                        titlesData: const FlTitlesData(
                          topTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            isCurved: true,
                            color: AppColors.primaryOrange,
                            barWidth: 2.2,
                            spots: List.generate(
                              list.length,
                              (i) =>
                                  FlSpot(i.toDouble(), conv(list[i].valueCm)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

/// Read-only Physique Transformation section driven by [startDate]..[endDate].
class UnifiedPhysiqueTransformationSection extends ConsumerWidget {
  const UnifiedPhysiqueTransformationSection({
    super.key,
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entriesAsync = ref.watch(physiqueEntriesProvider);
    final startYmd = DateFormat('yyyy-MM-dd').format(startDate);
    final endYmd = DateFormat('yyyy-MM-dd').format(endDate);

    final all = entriesAsync.valueOrNull ?? [];
    final inRange = all
        .where(
          (e) =>
              e.entryDate.compareTo(startYmd) >= 0 &&
              e.entryDate.compareTo(endYmd) <= 0 &&
              e.photos.isNotEmpty,
        )
        .toList();

    if (inRange.isEmpty) {
      return const AppEmptyState(
        icon: Icons.photo_camera_back_outlined,
        title: 'No physique photos in this period',
        subtitle:
            'Add progress photos in the Body → Physique section to compare before & after transformations.',
      );
    }

    final chrono = [...inRange]
      ..sort((a, b) => a.entryDate.compareTo(b.entryDate));
    final earliest = chrono.first;
    final latest = chrono.last;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _photoPreview(earliest, 'Earliest')),
              const SizedBox(width: 10),
              Expanded(child: _photoPreview(latest, 'Latest')),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PhysiqueCompareScreen(entries: all),
                ),
              ),
              icon: const Icon(Icons.compare_rounded, size: 17),
              label: const Text('Compare Two Dates'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _photoPreview(PhysiqueEntry entry, String badge) {
    final photo = entry.photos.first;
    final thumb = photo.thumbnailPath;
    final file = File(
      (thumb != null && thumb.isNotEmpty) ? thumb : photo.localFilePath,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 3 / 4,
            child: file.existsSync()
                ? Image.file(file, fit: BoxFit.cover)
                : Container(
                    color: AppColors.elevatedSurface,
                    child: const Icon(
                      Icons.broken_image_outlined,
                      color: AppColors.mutedText,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '$badge · ${entry.entryDate}',
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (entry.bodyWeight != null)
          Text(
            '${entry.bodyWeight!.toStringAsFixed(1)} kg',
            style: const TextStyle(
              color: AppColors.primaryOrange,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
      ],
    );
  }
}

Widget _miniMetric(String label, String value, Color accent) {
  return Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border, width: 0.75),
      ),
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
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: accent,
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    ),
  );
}
