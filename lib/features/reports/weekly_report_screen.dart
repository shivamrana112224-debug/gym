import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/analytics_repository.dart';
import '../physique/physique_report_summary_card.dart';

class WeeklyReportScreen extends ConsumerStatefulWidget {
  const WeeklyReportScreen({super.key});

  @override
  ConsumerState<WeeklyReportScreen> createState() => _WeeklyReportScreenState();
}

class _WeeklyReportScreenState extends ConsumerState<WeeklyReportScreen> {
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
            final setsDelta = data.completedSets - data.prevWeekSets;
            final volDelta = data.totalVolume - data.prevWeekVolume;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 84,
                        height: 84,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: (data.completedWorkouts / 6).clamp(0, 1),
                              strokeWidth: 8,
                              backgroundColor: AppColors.secondaryBackground,
                              valueColor: const AlwaysStoppedAnimation<Color>(
                                AppColors.success,
                              ),
                            ),
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${data.completedWorkouts}/6',
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Text(
                                    'Workouts',
                                    style: TextStyle(
                                      color: AppColors.secondaryText,
                                      fontSize: 10,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      Expanded(
                        child: Column(
                          children: [
                            _pplRow('Push', data.pushCompleted, AppColors.push),
                            const SizedBox(height: 6),
                            _pplRow('Pull', data.pullCompleted, AppColors.pull),
                            const SizedBox(height: 6),
                            _pplRow('Legs', data.legsCompleted, AppColors.legs),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.9,
                  children: [
                    _metricCard(
                      'Working Sets',
                      '${data.completedSets} / 80',
                      '${setsDelta >= 0 ? '+' : ''}$setsDelta vs prev week',
                    ),
                    _metricCard(
                      'Total Volume',
                      '${data.totalVolume.round()} kg',
                      '${volDelta >= 0 ? '+' : ''}${volDelta.round()} kg vs prev',
                    ),
                    _metricCard(
                      'Total Reps',
                      '${data.totalReps}',
                      '${data.totalDropSets} drop sets',
                    ),
                    _metricCard(
                      'Personal Records',
                      '${data.personalRecords.length}',
                      '${data.improvedExercises.length} improved',
                    ),
                  ],
                ),
                if (data.improvedExercises.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Exercises Showing Improvement',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: data.improvedExercises
                        .map(
                          (name) => Chip(
                            label: Text(
                              name,
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: AppColors.cardBackground,
                            side: const BorderSide(color: AppColors.success),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const PhysiqueReportSummaryCard(daysWindow: 7),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _pplRow(String label, int count, Color color) {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.primaryText, fontSize: 13),
          ),
        ),
        Text(
          '$count / 2',
          style: const TextStyle(
            color: AppColors.primaryText,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Widget _metricCard(String label, String value, String sub) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            sub,
            style: const TextStyle(
              color: AppColors.secondaryBlue,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
