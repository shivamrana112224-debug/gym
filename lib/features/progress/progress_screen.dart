import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../data/models/enums.dart';
import '../../data/models/exercise.dart';
import '../../data/repositories/analytics_repository.dart';
import '../reports/combined_report_center_screen.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';
import 'widgets/progress_widgets.dart';
import 'widgets/unified_analytics_sections.dart';

enum _GlobalPeriodMode {
  daily('Daily'),
  weekly('Weekly'),
  monthly('Monthly'),
  yearly('Yearly'),
  allTime('All Time'),
  custom('Custom');

  const _GlobalPeriodMode(this.label);
  final String label;
}

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  _GlobalPeriodMode _periodMode = _GlobalPeriodMode.weekly;
  DateTime _anchorDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  int _selectedExerciseId = 1;
  int _exerciseChartMode = 0; // 0 = Weight, 1 = Reps

  (DateTime start, DateTime end, String label) _currentWindow(
    DateTimeRange? customRange,
  ) {
    final now = DateTime.now();
    switch (_periodMode) {
      case _GlobalPeriodMode.daily:
        final d = DateTime(
          _anchorDate.year,
          _anchorDate.month,
          _anchorDate.day,
        );
        return (d, d, DateFormat('EEE, MMM d, yyyy').format(d));
      case _GlobalPeriodMode.weekly:
        final start = AnalyticsRepository.startOfWeek(_anchorDate);
        final end = start.add(const Duration(days: 6));
        return (
          start,
          end,
          '${DateFormat('MMM d').format(start)} – ${DateFormat('MMM d, yyyy').format(end)}',
        );
      case _GlobalPeriodMode.monthly:
        final start = DateTime(_anchorDate.year, _anchorDate.month, 1);
        final end = DateTime(_anchorDate.year, _anchorDate.month + 1, 0);
        return (start, end, DateFormat('MMMM yyyy').format(start));
      case _GlobalPeriodMode.yearly:
        final start = DateTime(_anchorDate.year, 1, 1);
        final end = DateTime(_anchorDate.year, 12, 31);
        return (start, end, '${_anchorDate.year}');
      case _GlobalPeriodMode.allTime:
        final start = DateTime(2020, 1, 1);
        final end = DateTime(now.year, now.month, now.day);
        return (start, end, 'All Time');
      case _GlobalPeriodMode.custom:
        final r =
            customRange ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 27)),
              end: now,
            );
        return (
          r.start,
          r.end,
          '${DateFormat('MMM d').format(r.start)} – ${DateFormat('MMM d, yyyy').format(r.end)}',
        );
    }
  }

  void _syncProvidersForWindow(DateTime start, DateTime end) {
    if (_periodMode == _GlobalPeriodMode.allTime) {
      ref.read(progressDateFilterProvider.notifier).state =
          DateRangeFilter.allTime;
    } else {
      ref.read(customDateRangeProvider.notifier).state = DateTimeRange(
        start: start,
        end: end,
      );
      ref.read(progressDateFilterProvider.notifier).state =
          DateRangeFilter.custom;
    }
  }

  void _shiftPeriod(int delta) {
    setState(() {
      switch (_periodMode) {
        case _GlobalPeriodMode.daily:
          _anchorDate = _anchorDate.add(Duration(days: delta));
          break;
        case _GlobalPeriodMode.weekly:
          _anchorDate = _anchorDate.add(Duration(days: 7 * delta));
          break;
        case _GlobalPeriodMode.monthly:
          _anchorDate = DateTime(
            _anchorDate.year,
            _anchorDate.month + delta,
            1,
          );
          break;
        case _GlobalPeriodMode.yearly:
          _anchorDate = DateTime(_anchorDate.year + delta, 1, 1);
          break;
        case _GlobalPeriodMode.allTime:
        case _GlobalPeriodMode.custom:
          break;
      }
    });
    final w = _currentWindow(ref.read(customDateRangeProvider));
    _syncProvidersForWindow(w.$1, w.$2);
  }

  Future<void> _selectPeriodMode(_GlobalPeriodMode mode) async {
    if (mode == _GlobalPeriodMode.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2020, 1, 1),
        lastDate: now,
        initialDateRange:
            ref.read(customDateRangeProvider) ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 27)),
              end: now,
            ),
      );
      if (picked != null) {
        setState(() => _periodMode = mode);
        ref.read(customDateRangeProvider.notifier).state = picked;
        ref.read(progressDateFilterProvider.notifier).state =
            DateRangeFilter.custom;
      }
      return;
    }
    setState(() => _periodMode = mode);
    final w = _currentWindow(ref.read(customDateRangeProvider));
    _syncProvidersForWindow(w.$1, w.$2);
  }

  String _deltaText(num current, num previous) {
    if (previous <= 0) {
      return current > 0 ? 'New activity' : 'No prior data';
    }
    final diff = current - previous;
    if (diff == 0) return 'Unchanged';
    final pct = ((diff / previous) * 100).round();
    final sign = diff > 0 ? '+' : '';
    return '$sign$pct% vs prev';
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(progressDateFilterProvider);
    final customRange = ref.watch(customDateRangeProvider);
    final statsAsync = ref.watch(overallStatsProvider);
    final exercisesAsync = ref.watch(allExercisesProvider);
    final window = _currentWindow(customRange);
    final startDate = window.$1;
    final endDate = window.$2;
    final windowLabel = window.$3;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed unified header + global date filter
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Progress',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Unified analytics across your fitness',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppIconButton(
                        tooltip: 'Combined Reports & Export',
                        icon: Icons.summarize_outlined,
                        color: AppColors.primaryOrange,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CombinedReportCenterScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _GlobalPeriodMode.values.map((m) {
                        final selected = _periodMode == m;
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(
                              m.label,
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : AppColors.secondaryText,
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            selected: selected,
                            selectedColor: AppColors.primaryOrange,
                            backgroundColor: AppColors.cardBackground,
                            side: BorderSide(
                              color: selected
                                  ? AppColors.primaryOrange
                                  : AppColors.border,
                              width: 0.8,
                            ),
                            onSelected: (_) => _selectPeriodMode(m),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border, width: 0.8),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            size: 20,
                          ),
                          onPressed:
                              (_periodMode == _GlobalPeriodMode.allTime ||
                                  _periodMode == _GlobalPeriodMode.custom)
                              ? null
                              : () => _shiftPeriod(-1),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              if (_periodMode == _GlobalPeriodMode.custom) {
                                _selectPeriodMode(_GlobalPeriodMode.custom);
                              }
                            },
                            child: Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.date_range_rounded,
                                    size: 15,
                                    color: AppColors.primaryOrange,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      windowLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.primaryText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                          ),
                          onPressed:
                              (_periodMode == _GlobalPeriodMode.allTime ||
                                  _periodMode == _GlobalPeriodMode.custom)
                              ? null
                              : () => _shiftPeriod(1),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Unified Vertically Scrollable Analytics Dashboard
            Expanded(
              child: ListView(
                key: const PageStorageKey<String>('progress_unified_scroll'),
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                children: [
                  const AppSectionHeader(title: 'Workout Analytics'),
                  const SizedBox(height: 10),
                  statsAsync.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (e, _) => Text('Error: $e'),
                    data: (stats) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildStatsGrid(stats),
                        const SizedBox(height: 12),
                        TrainingVolumeChart(buckets: stats.weeklyVolumeBuckets),
                        const SizedBox(height: 12),
                        MuscleVolumeDonut(
                          groupedMuscleSets: stats.groupedMuscleSets,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  exercisesAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (e, _) => Text('Error: $e'),
                    data: (exercises) => _buildExerciseProgressionCard(
                      exercises,
                      filter,
                      customRange,
                    ),
                  ),

                  const SizedBox(height: 22),
                  const AppSectionHeader(title: 'Nutrition Analytics'),
                  const SizedBox(height: 10),
                  UnifiedNutritionAnalyticsSection(
                    startDate: startDate,
                    endDate: endDate,
                  ),

                  const SizedBox(height: 22),
                  const AppSectionHeader(title: 'Body Weight'),
                  const SizedBox(height: 10),
                  UnifiedBodyWeightAnalyticsSection(
                    startDate: startDate,
                    endDate: endDate,
                  ),

                  const SizedBox(height: 22),
                  const AppSectionHeader(title: 'Body Measurements'),
                  const SizedBox(height: 10),
                  UnifiedBodyMeasurementsAnalyticsSection(
                    startDate: startDate,
                    endDate: endDate,
                  ),

                  const SizedBox(height: 22),
                  const AppSectionHeader(title: 'Physique Transformation'),
                  const SizedBox(height: 10),
                  UnifiedPhysiqueTransformationSection(
                    startDate: startDate,
                    endDate: endDate,
                  ),

                  const SizedBox(height: 22),
                  const AppSectionHeader(title: 'Reports'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const WeeklyReportScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.calendar_view_week, size: 16),
                          label: const Text('Weekly'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const MonthlyReportScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.calendar_month, size: 16),
                          label: const Text('Monthly'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const CombinedReportCenterScreen(),
                        ),
                      ),
                      icon: const Icon(Icons.summarize_outlined, size: 16),
                      label: const Text('Custom & Combined Reports'),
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

  Widget _buildStatsGrid(OverallStats stats) {
    final consistencyVals = stats.weeklyConsistencyBuckets
        .map((b) => b.value)
        .toList();
    final setVals = stats.weeklySetBuckets.map((b) => b.value).toList();
    final volVals = stats.weeklyVolumeBuckets.map((b) => b.value).toList();

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.5,
      children: [
        PremiumStatCard(
          icon: Icons.calendar_today_outlined,
          label: 'Workouts',
          value: stats.totalWorkouts,
          suffix: '',
          deltaText: _deltaText(stats.totalWorkouts, stats.prevWorkouts),
          isPositive: stats.totalWorkouts > stats.prevWorkouts,
          accentColor: AppColors.primaryOrange,
          sparklineValues: consistencyVals,
        ),
        PremiumStatCard(
          icon: Icons.layers_outlined,
          label: 'Working Sets',
          value: stats.completedWorkingSets,
          suffix: '',
          deltaText: _deltaText(
            stats.completedWorkingSets,
            stats.prevWorkingSets,
          ),
          isPositive: stats.completedWorkingSets > stats.prevWorkingSets,
          accentColor: AppColors.water,
          sparklineValues: setVals,
        ),
        PremiumStatCard(
          icon: Icons.trending_up,
          label: 'Training Volume',
          value: stats.totalVolume.round(),
          suffix: ' kg',
          deltaText: _deltaText(stats.totalVolume, stats.prevVolume),
          isPositive: stats.totalVolume > stats.prevVolume,
          accentColor: AppColors.dropSet,
          sparklineValues: volVals,
        ),
        PremiumStatCard(
          icon: Icons.emoji_events_outlined,
          label: 'Personal Records',
          value: stats.personalRecordsCount,
          suffix: '',
          deltaText: stats.personalRecordsCount > 0
              ? '+${stats.personalRecordsCount} in period'
              : 'No PRs yet',
          isPositive: stats.personalRecordsCount > 0,
          accentColor: AppColors.success,
          sparklineValues: consistencyVals,
        ),
      ],
    );
  }

  Widget _buildExerciseProgressionCard(
    List<Exercise> exercises,
    DateRangeFilter filter,
    DateTimeRange? customRange,
  ) {
    final selectedEx = exercises.firstWhere(
      (e) => e.id == _selectedExerciseId,
      orElse: () => exercises.first,
    );
    final analytics = ref.watch(analyticsRepositoryProvider);
    ref.watch(workoutDataVersionProvider);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Exercise Progression',
            style: TextStyle(
              color: AppColors.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.secondaryBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: selectedEx.id,
                isExpanded: true,
                dropdownColor: AppColors.cardBackground,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                items: exercises
                    .map(
                      (e) => DropdownMenuItem(
                        value: e.id,
                        child: Row(
                          children: [
                            ExerciseThumbnail(assetPath: e.assetPath, size: 28),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                e.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedExerciseId = val);
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _chartModePill('Weight', 0),
              const SizedBox(width: 8),
              _chartModePill('Reps', 1),
            ],
          ),
          const SizedBox(height: 10),
          FutureBuilder<List<ExerciseSessionPoint>>(
            future: analytics.getExerciseHistory(selectedEx.id, filter: filter),
            builder: (context, snap) {
              final points = snap.data ?? [];
              if (points.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No logged sessions for this exercise in the selected period.',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                );
              }
              final bestWeight = points.fold<double>(
                0,
                (m, p) => p.maxWeight > m ? p.maxWeight : m,
              );
              final totalSets = points.fold<int>(
                0,
                (s, p) => s + p.sets.length,
              );
              final totalVol = points.fold<double>(0, (s, p) => s + p.volume);

              return Column(
                children: [
                  Row(
                    children: [
                      _miniMetric('Best', '${_fmt(bestWeight)} kg'),
                      const SizedBox(width: 8),
                      _miniMetric('Sets', '$totalSets'),
                      const SizedBox(width: 8),
                      _miniMetric('Volume', '${totalVol.round()} kg'),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 160,
                    child: LineChart(
                      duration: AppMotion.effective(
                        context,
                        AppMotion.chartAnimation,
                      ),
                      curve: AppMotion.easeOut,
                      LineChartData(
                        lineTouchData: LineTouchData(
                          touchTooltipData: LineTouchTooltipData(
                            getTooltipColor: (_) =>
                                AppColors.secondaryBackground,
                          ),
                        ),
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: AppColors.border,
                            strokeWidth: 0.7,
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 34,
                              getTitlesWidget: (v, _) => Text(
                                v.toInt().toString(),
                                style: const TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              interval: (points.length / 4)
                                  .ceilToDouble()
                                  .clamp(1, 10),
                              getTitlesWidget: (v, _) {
                                final i = v.toInt();
                                if (i < 0 || i >= points.length) {
                                  return const SizedBox.shrink();
                                }
                                return Text(
                                  points[i].date.substring(5),
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 10,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        lineBarsData: [
                          LineChartBarData(
                            spots: List.generate(points.length, (i) {
                              final y = _exerciseChartMode == 0
                                  ? points[i].maxWeight
                                  : points[i].bestReps.toDouble();
                              return FlSpot(i.toDouble(), y);
                            }),
                            isCurved: true,
                            color: AppColors.primaryOrange,
                            barWidth: 2.5,
                            belowBarData: BarAreaData(
                              show: true,
                              color: AppColors.primaryOrange.withValues(
                                alpha: 0.14,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _miniMetric(String label, String value) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.secondaryBackground,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chartModePill(String label, int mode) {
    final active = _exerciseChartMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _exerciseChartMode = mode),
      child: AnimatedContainer(
        duration: AppMotion.effective(context, AppMotion.smallTransition),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active
              ? AppColors.primaryOrange
              : AppColors.secondaryBackground,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? AppColors.primaryText : AppColors.secondaryText,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}
