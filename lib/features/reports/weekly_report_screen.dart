import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/enums.dart';
import '../../data/repositories/analytics_repository.dart';
import '../physique/physique_report_summary_card.dart';

class WeeklyReportScreen extends ConsumerStatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  ConsumerState<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends ConsumerState<WeeklyReportScreen> {
  static const List<String> _dayLabels = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  late DateTime _weekStart;

  @override
  void initState() {
    super.initState();
    _weekStart = AnalyticsRepository.startOfWeek(DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    final analytics = ref.watch(analyticsRepositoryProvider);
    ref.watch(workoutDataVersionProvider);
    final weekEnd = _weekStart.add(const Duration(days: 6));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Weekly Report')),
      body: SafeArea(
        child: FutureBuilder<WeeklyReportData>(
          future: analytics.getWeeklyReport(_weekStart),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final data = snap.data!;
            final setsPct = ((data.completedSets / 80) * 100)
                .clamp(0, 100)
                .round();
            final workoutPct = ((data.completedWorkouts / 6) * 100)
                .clamp(0, 100)
                .round();
            final volStr = NumberFormat(
              '#,###',
            ).format(data.totalVolume.round());

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _weekStart = _weekStart.subtract(
                            const Duration(days: 7),
                          );
                        });
                      },
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      '${DateFormat('MMM d').format(_weekStart)} – ${DateFormat('MMM d, yyyy').format(weekEnd)}',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        setState(() {
                          _weekStart = _weekStart.add(const Duration(days: 7));
                        });
                      },
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildWeeklyPerformanceCard(data, workoutPct),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.75,
                  children: [
                    _metricCard(
                      icon: Icons.layers_rounded,
                      accent: AppColors.primaryOrange,
                      label: 'Working Sets',
                      value: '${data.completedSets} / 80',
                      sub: '$setsPct% completed',
                    ),
                    _metricCard(
                      icon: Icons.trending_up_rounded,
                      accent: AppColors.info,
                      label: 'Training Volume',
                      value: '$volStr kg',
                      sub: 'Total this week',
                    ),
                    _metricCard(
                      icon: Icons.loop_rounded,
                      accent: AppColors.dropSet,
                      label: 'Total Reps',
                      value: '${data.totalReps}',
                      sub: '${data.totalDropSets} drop sets',
                    ),
                    _metricCard(
                      icon: Icons.emoji_events_rounded,
                      accent: AppColors.success,
                      label: 'Personal Records',
                      value: '${data.personalRecords.length}',
                      sub: data.personalRecords.isEmpty
                          ? 'No new records'
                          : '${data.improvedExercises.length} improved',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _buildTrainingVolumeCard(data, volStr),
                const SizedBox(height: 12),
                _buildDrilldownCard(context, data),
                const SizedBox(height: 12),
                const PhysiqueReportSummaryCard(daysWindow: 7),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildWeeklyPerformanceCard(WeeklyReportData data, int workoutPct) {
    final today = DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                size: 18,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Weekly Performance',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 0.75),
                ),
                child: Text(
                  '${data.completedWorkouts} of 6 workouts',
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              SizedBox(
                width: 92,
                height: 92,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: (data.completedWorkouts / 6).clamp(0.0, 1.0),
                      strokeWidth: 8,
                      strokeCap: StrokeCap.round,
                      backgroundColor: AppColors.elevatedSurface,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primaryOrange,
                      ),
                    ),
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$workoutPct%',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${data.completedWorkouts}/6\nWorkouts',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 9.5,
                              height: 1.15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  children: [
                    _pplProgressRow('Push', data.pushCompleted, AppColors.push),
                    const SizedBox(height: 10),
                    _pplProgressRow('Pull', data.pullCompleted, AppColors.pull),
                    const SizedBox(height: 10),
                    _pplProgressRow('Legs', data.legsCompleted, AppColors.legs),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppColors.border),
          const SizedBox(height: 10),
          Row(
            children: List.generate(7, (i) {
              final weekday = i + 1;
              final dayDate = _weekStart.add(Duration(days: i));
              final s = data.sessionsByWeekday[weekday];
              final isRest = weekday == DateTime.sunday;
              final isDone =
                  s != null &&
                  (s.status == SessionStatus.completed ||
                      s.status == SessionStatus.partial ||
                      s.totalCompletedSets > 0);
              final isPast = dayDate.isBefore(todayOnly);
              final catColor = AppColors.forCategory(
                s?.template?.category ??
                    (weekday == DateTime.monday || weekday == DateTime.thursday
                        ? WorkoutCategory.push
                        : (weekday == DateTime.tuesday ||
                                  weekday == DateTime.friday
                              ? WorkoutCategory.pull
                              : (isRest
                                    ? WorkoutCategory.rest
                                    : WorkoutCategory.legs))),
              );

              Widget badge;
              if (isRest) {
                badge = Container(
                  width: 34,
                  height: 24,
                  decoration: BoxDecoration(
                    color: AppColors.elevatedSurface,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.hotel_rounded,
                    size: 14,
                    color: AppColors.secondaryText,
                  ),
                );
              } else if (isDone) {
                badge = Container(
                  width: 34,
                  height: 24,
                  decoration: BoxDecoration(
                    color: catColor.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: catColor.withValues(alpha: 0.45),
                      width: 0.8,
                    ),
                  ),
                  child: Icon(Icons.check_rounded, size: 15, color: catColor),
                );
              } else if (isPast) {
                badge = Container(
                  width: 34,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.elevatedSurface,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Text(
                    '—',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              } else {
                badge = Container(
                  width: 34,
                  height: 24,
                  decoration: BoxDecoration(
                    color: AppColors.elevatedSurface.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: const Icon(
                    Icons.circle_outlined,
                    size: 13,
                    color: AppColors.secondaryText,
                  ),
                );
              }

              return Expanded(
                child: Column(
                  children: [
                    Text(
                      _dayLabels[i],
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 5),
                    badge,
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _pplProgressRow(String label, int count, Color color) {
    final ratio = (count / 2).clamp(0.0, 1.0);
    return Row(
      children: [
        Icon(Icons.fitness_center_rounded, size: 14, color: color),
        const SizedBox(width: 6),
        SizedBox(
          width: 38,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 6,
              backgroundColor: AppColors.elevatedSurface,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '$count / 2',
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _metricCard({
    required IconData icon,
    required Color accent,
    required String label,
    required String value,
    required String sub,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: 0.14), AppColors.cardBackground],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.3), width: 0.85),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingVolumeCard(WeeklyReportData data, String volStr) {
    final dailyVolumes = List<double>.generate(7, (i) {
      final s = data.sessionsByWeekday[i + 1];
      return s?.totalVolume ?? 0;
    });
    final maxRaw = dailyVolumes.fold<double>(0, math.max);
    final maxScale = maxRaw <= 0
        ? 6000.0
        : ((maxRaw / 2000).ceil() * 2000).toDouble().clamp(2000.0, 100000.0);

    String axisLabel(double val) {
      if (val <= 0) return '0';
      if (val >= 1000) return '${(val / 1000).round()}k';
      return '${val.round()}';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.bar_chart_rounded,
                size: 18,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Training Volume',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '$volStr kg lifted this week',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.elevatedSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border, width: 0.75),
                ),
                child: const Text(
                  'Daily Volume',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 126,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SizedBox(
                  width: 28,
                  height: 102,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        axisLabel(maxScale),
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        axisLabel(maxScale * 2 / 3),
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 10,
                        ),
                      ),
                      Text(
                        axisLabel(maxScale / 3),
                        style: const TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 10,
                        ),
                      ),
                      const Text(
                        '0',
                        style: TextStyle(
                          color: AppColors.mutedText,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: List.generate(7, (i) {
                      final v = dailyVolumes[i];
                      final weekday = i + 1;
                      final s = data.sessionsByWeekday[weekday];
                      final catColor = AppColors.forCategory(
                        s?.template?.category ??
                            (weekday == DateTime.monday ||
                                    weekday == DateTime.thursday
                                ? WorkoutCategory.push
                                : (weekday == DateTime.tuesday ||
                                          weekday == DateTime.friday
                                      ? WorkoutCategory.pull
                                      : (weekday == DateTime.sunday
                                            ? WorkoutCategory.rest
                                            : WorkoutCategory.legs))),
                      );
                      final barH = v <= 0
                          ? 4.0
                          : ((v / maxScale) * 86).clamp(8.0, 86.0);

                      return Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (v > 0)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Text(
                                  '${NumberFormat('#,###').format(v.round())} kg',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryText,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            Container(
                              width: 26,
                              height: barH,
                              decoration: BoxDecoration(
                                color: v > 0
                                    ? catColor
                                    : AppColors.elevatedSurface,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(6),
                                  bottom: Radius.circular(2),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _dayLabels[i],
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 10.5,
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrilldownCard(BuildContext context, WeeklyReportData data) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        children: [
          _drilldownTile(
            icon: Icons.fitness_center_rounded,
            iconColor: AppColors.primaryOrange,
            title: 'Muscle Group Breakdown',
            subtitle: 'Sets completed per muscle',
            onTap: () => _showMuscleBreakdownSheet(context, data),
          ),
          const Divider(height: 1, color: AppColors.border, indent: 14),
          _drilldownTile(
            icon: Icons.emoji_events_rounded,
            iconColor: AppColors.legs,
            title: 'Exercise Performance',
            subtitle: 'Strength improvements and records',
            onTap: () => _showExercisePerformanceSheet(context, data),
          ),
          const Divider(height: 1, color: AppColors.border, indent: 14),
          _drilldownTile(
            icon: Icons.bar_chart_rounded,
            iconColor: AppColors.info,
            title: 'Weekly Comparison',
            subtitle: 'Compare with previous weeks',
            onTap: () => _showWeeklyComparisonSheet(context, data),
          ),
        ],
      ),
    );
  }

  Widget _drilldownTile({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.secondaryText,
            ),
          ],
        ),
      ),
    );
  }

  void _showMuscleBreakdownSheet(BuildContext context, WeeklyReportData data) {
    final counts = <String, int>{};
    for (final s in data.sessionsByWeekday.values) {
      if (s == null) continue;
      for (final se in s.exercises) {
        final muscle = se.exercise?.primaryMuscle ?? 'Other';
        counts[muscle] = (counts[muscle] ?? 0) + se.completedSetsCount;
      }
    }
    final sorted = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    _showSimpleSheet(
      context: context,
      title: 'Muscle Group Breakdown',
      child: sorted.isEmpty
          ? const Text(
              'No working sets recorded this week yet.',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 13),
            )
          : Column(
              children: sorted
                  .map(
                    (e) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            e.key,
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${e.value} sets',
                            style: const TextStyle(
                              color: AppColors.primaryOrange,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }

  void _showExercisePerformanceSheet(
    BuildContext context,
    WeeklyReportData data,
  ) {
    _showSimpleSheet(
      context: context,
      title: 'Exercise Performance',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Personal Records (${data.personalRecords.length})',
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (data.personalRecords.isEmpty)
            const Text(
              'No new personal records this week.',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 13),
            )
          else
            ...data.personalRecords.map(
              (pr) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $pr',
                  style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          const SizedBox(height: 14),
          Text(
            'Improved Exercises (${data.improvedExercises.length})',
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          if (data.improvedExercises.isEmpty)
            const Text(
              'Keep training consistently to log strength improvements.',
              style: TextStyle(color: AppColors.secondaryText, fontSize: 13),
            )
          else
            ...data.improvedExercises.map(
              (name) => Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  '• $name',
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showWeeklyComparisonSheet(BuildContext context, WeeklyReportData data) {
    final setsDelta = data.completedSets - data.prevWeekSets;
    final volDelta = data.totalVolume - data.prevWeekVolume;
    final workoutsDelta = data.completedWorkouts - data.prevWeekWorkouts;

    _showSimpleSheet(
      context: context,
      title: 'Weekly Comparison',
      child: Column(
        children: [
          _cmpRow(
            'Workouts Completed',
            '${data.completedWorkouts} vs ${data.prevWeekWorkouts}',
            '${workoutsDelta >= 0 ? '+' : ''}$workoutsDelta',
            workoutsDelta >= 0,
          ),
          const SizedBox(height: 10),
          _cmpRow(
            'Working Sets',
            '${data.completedSets} vs ${data.prevWeekSets}',
            '${setsDelta >= 0 ? '+' : ''}$setsDelta sets',
            setsDelta >= 0,
          ),
          const SizedBox(height: 10),
          _cmpRow(
            'Training Volume',
            '${NumberFormat('#,###').format(data.totalVolume.round())} vs ${NumberFormat('#,###').format(data.prevWeekVolume.round())} kg',
            '${volDelta >= 0 ? '+' : ''}${NumberFormat('#,###').format(volDelta.round())} kg',
            volDelta >= 0,
          ),
        ],
      ),
    );
  }

  Widget _cmpRow(String label, String detail, String delta, bool positive) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                detail,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        Text(
          delta,
          style: TextStyle(
            color: positive ? AppColors.success : AppColors.error,
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  void _showSimpleSheet({
    required BuildContext context,
    required String title,
    required Widget child,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.cardBackground,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}
