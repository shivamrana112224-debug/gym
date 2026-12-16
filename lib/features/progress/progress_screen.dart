import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../data/models/enums.dart';
import '../../data/models/exercise.dart';
import '../../data/repositories/analytics_repository.dart';
import '../body_progress/body_measurements_view.dart';
import '../body_progress/body_weight_view.dart';
import '../nutrition/nutrition_analytics_view.dart';
import '../physique/physique_journal_view.dart';
import '../reports/combined_report_center_screen.dart';
import '../reports/monthly_report_screen.dart';
import '../reports/weekly_report_screen.dart';
import 'widgets/progress_widgets.dart';

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  int _sectionIndex =
      0; // 0=Workouts, 1=Nutrition, 2=Weight, 3=Measures, 4=Physique
  bool _isWeeklyMode = true;
  int _selectedExerciseId = 1;
  int _exerciseChartMode = 0; // 0 = Weight, 1 = Reps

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

  Future<void> _selectFilter(DateRangeFilter f) async {
    if (f == DateRangeFilter.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2024, 1, 1),
        lastDate: now,
        initialDateRange:
            ref.read(customDateRangeProvider) ??
            DateTimeRange(
              start: now.subtract(const Duration(days: 27)),
              end: now,
            ),
      );
      if (picked != null) {
        ref.read(customDateRangeProvider.notifier).state = picked;
        ref.read(progressDateFilterProvider.notifier).state = f;
      }
      return;
    }
    ref.read(progressDateFilterProvider.notifier).state = f;
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(progressDateFilterProvider);
    final customRange = ref.watch(customDateRangeProvider);
    final statsAsync = ref.watch(overallStatsProvider);
    final exercisesAsync = ref.watch(allExercisesProvider);

    final filterLabel = filter == DateRangeFilter.custom && customRange != null
        ? '${DateFormat('MMM d').format(customRange.start)}–${DateFormat('MMM d').format(customRange.end)}'
        : filter.label;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed header & controls — never scroll away
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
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
                              'Track your performance & growth',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Combined Reports & Export',
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CombinedReportCenterScreen(),
                          ),
                        ),
                        icon: const Icon(
                          Icons.summarize_outlined,
                          color: AppColors.primaryOrange,
                        ),
                      ),
                      if (_sectionIndex == 0)
                        PopupMenuButton<DateRangeFilter>(
                          initialValue: filter,
                          color: AppColors.cardBackground,
                          onSelected: _selectFilter,
                          itemBuilder: (_) => DateRangeFilter.values
                              .map(
                                (f) => PopupMenuItem(
                                  value: f,
                                  child: Text(
                                    f.label,
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.border,
                                width: 0.8,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  filterLabel,
                                  style: const TextStyle(
                                    color: AppColors.primaryText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 16,
                                  color: AppColors.secondaryText,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final sec in const [
                          (0, 'Workouts'),
                          (1, 'Nutrition'),
                          (2, 'Weight'),
                          (3, 'Measures'),
                          (4, 'Physique'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(sec.$2),
                              selected: _sectionIndex == sec.$1,
                              selectedColor: AppColors.primaryOrange,
                              onSelected: (_) =>
                                  setState(() => _sectionIndex = sec.$1),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_sectionIndex == 0) ...[
                    const SizedBox(height: 8),
                    PremiumSegmentedControl<bool>(
                      selectedValue: _isWeeklyMode,
                      options: const [
                        SegmentOption(value: true, label: 'Weekly'),
                        SegmentOption(value: false, label: 'Monthly'),
                      ],
                      onChanged: (weekly) {
                        setState(() => _isWeeklyMode = weekly);
                        ref
                            .read(progressDateFilterProvider.notifier)
                            .state = weekly
                            ? DateRangeFilter.thisWeek
                            : DateRangeFilter.thisMonth;
                      },
                    ),
                  ],
                ],
              ),
            ),
            // Independently scrollable analytics or physique journal content
            if (_sectionIndex == 1)
              Expanded(
                child: NutritionAnalyticsView(
                  daysWindow: _isWeeklyMode ? 7 : 30,
                ),
              )
            else if (_sectionIndex == 2)
              const Expanded(child: BodyWeightView())
            else if (_sectionIndex == 3)
              const Expanded(child: BodyMeasurementsView())
            else if (_sectionIndex == 4)
              const Expanded(child: PhysiqueJournalView())
            else
              Expanded(
                child: ListView(
                  key: const PageStorageKey<String>('progress_scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  children: [
                    statsAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (e, _) => Text('Error: $e'),
                      data: (stats) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildStatsGrid(stats),
                            const SizedBox(height: 12),
                            TrainingVolumeChart(
                              buckets: stats.weeklyVolumeBuckets,
                            ),
                            const SizedBox(height: 12),
                            MuscleVolumeDonut(
                              groupedMuscleSets: stats.groupedMuscleSets,
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const WeeklyReportScreen(),
                                        ),
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.primaryOrange,
                                      side: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.calendar_view_week,
                                      size: 16,
                                    ),
                                    label: const Text('Weekly Report'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const MonthlyReportScreen(),
                                        ),
                                      );
                                    },
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.primaryOrange,
                                      side: const BorderSide(
                                        color: AppColors.border,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 11,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.calendar_month,
                                      size: 16,
                                    ),
                                    label: const Text('Monthly Report'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    exercisesAsync.when(
                      loading: () => const SizedBox.shrink(),
                      error: (e, _) => Text('Error: $e'),
                      data: (exercises) => _buildExerciseProgressionCard(
                        exercises,
                        filter,
                        customRange,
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
