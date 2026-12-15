import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_hero_image.dart';
import '../../data/models/exercise.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/seed/ppl_seed_data.dart';

class ExerciseDetailScreen extends ConsumerWidget {
  const ExerciseDetailScreen({super.key, required this.exerciseId});

  final int exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(workoutRepositoryProvider);
    final analytics = ref.watch(analyticsRepositoryProvider);
    ref.watch(workoutDataVersionProvider);

    return FutureBuilder<Exercise?>(
      future: repo.getExerciseById(exerciseId),
      builder: (context, exSnap) {
        final ex = exSnap.data;
        if (ex == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        final te = PplSeedData.templateExercises
            .where((t) => t.exerciseId == ex.id)
            .firstOrNull;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(title: Text(ex.name)),
          body: SafeArea(
            child: FutureBuilder<List<ExerciseSessionPoint>>(
              future: analytics.getExerciseHistory(ex.id),
              builder: (context, histSnap) {
                final points = histSnap.data ?? [];

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    Hero(
                      tag: 'plan_ex_${ex.id}',
                      child: ExerciseHeroImage(
                        thumbnailAssetPath: ex.assetPath,
                        maxHeight: 205,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        MuscleGroupChip(
                          label: ex.primaryMuscle,
                          isPrimary: true,
                        ),
                        ...ex.secondaryMuscles.map(
                          (m) => MuscleGroupChip(label: m),
                        ),
                        if (ex.dropSetEligible)
                          CategoryBadge.dropSet(compact: false),
                      ],
                    ),
                    if (te != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Target: ${te.prescribedSets} sets × ${te.repRangeMin}–${te.repRangeMax}${ex.isUnilateral ? ' / leg' : ' reps'} • Rest ${te.restReference}',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 13,
                        ),
                      ),
                    ],
                    if (ex.notes.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.75,
                          ),
                        ),
                        child: Text(
                          ex.notes,
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    const Text(
                      'Weight Progression',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (points.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.75,
                          ),
                        ),
                        child: const Text(
                          'No sessions logged for this exercise yet.',
                          style: TextStyle(color: AppColors.secondaryText),
                        ),
                      )
                    else ...[
                      Container(
                        height: 180,
                        padding: const EdgeInsets.fromLTRB(12, 16, 16, 8),
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.75,
                          ),
                        ),
                        child: LineChart(
                          duration: AppMotion.effective(
                            context,
                            AppMotion.chartAnimation,
                          ),
                          curve: AppMotion.easeOut,
                          LineChartData(
                            borderData: FlBorderData(show: false),
                            gridData: const FlGridData(
                              show: true,
                              drawVerticalLine: false,
                            ),
                            titlesData: const FlTitlesData(
                              topTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            lineBarsData: [
                              LineChartBarData(
                                spots: List.generate(
                                  points.length,
                                  (i) =>
                                      FlSpot(i.toDouble(), points[i].maxWeight),
                                ),
                                isCurved: true,
                                color: AppColors.primaryOrange,
                                barWidth: 3,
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
                      const SizedBox(height: 16),
                      const Text(
                        'Exercise History',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...points.reversed.map(
                        (p) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.border,
                                width: 0.75,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      p.date,
                                      style: const TextStyle(
                                        color: AppColors.primaryText,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Max ${p.maxWeight} kg • ${p.weightType.shortLabel}',
                                      style: const TextStyle(
                                        color: AppColors.primaryOrange,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  p.sets
                                      .map((s) => '${s.weight} × ${s.reps}')
                                      .join(', '),
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
