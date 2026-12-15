import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/workout_session.dart';
import '../workout/daily_workout_screen.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionByIdProvider(sessionId));

    return sessionAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (session) {
        if (session == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Session not found.')),
          );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text('${session.template?.name ?? 'Workout'} — Detail'),
            actions: [
              IconButton(
                tooltip: 'Edit Session',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          DailyWorkoutScreen(sessionId: session.id!),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Delete Session',
                icon: const Icon(Icons.delete_outline, color: AppColors.push),
                onPressed: () => _confirmDelete(context, ref, session),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(
                  '${session.workoutDate} • ${session.status.label}',
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _summaryBox(
                      '${session.completedExercisesCount}/${session.exercises.length}',
                      'Exercises',
                    ),
                    const SizedBox(width: 10),
                    _summaryBox(
                      '${session.totalCompletedSets}/${session.totalPrescribedSets}',
                      'Sets',
                    ),
                    const SizedBox(width: 10),
                    _summaryBox('${session.totalVolume.round()} kg', 'Volume'),
                  ],
                ),
                const SizedBox(height: 16),
                ...session.exercises.map((se) {
                  final ex = se.exercise;
                  final completedSets = se.sets
                      .where((s) => s.isCompleted)
                      .toList();
                  final completedDrops = se.dropSets
                      .where((d) => d.isCompleted)
                      .toList();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExerciseThumbnail(
                            assetPath: ex?.assetPath ?? '',
                            size: 54,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        ex?.name ?? 'Exercise',
                                        style: const TextStyle(
                                          color: AppColors.primaryText,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (completedDrops.isNotEmpty)
                                      CategoryBadge.dropSet(),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${completedSets.length} sets • ${se.weightType.shortLabel}',
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                if (completedSets.isEmpty)
                                  const Text(
                                    'No completed sets',
                                    style: TextStyle(
                                      color: AppColors.secondaryText,
                                      fontSize: 12,
                                    ),
                                  )
                                else
                                  Text(
                                    completedSets
                                        .map(
                                          (s) =>
                                              '${_fmt(s.weight)} × ${s.reps ?? 0}',
                                        )
                                        .join(', '),
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                if (completedDrops.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Drop: ${completedDrops.map((d) => '${_fmt(d.weight)} × ${d.reps ?? 0}').join(' → ')}',
                                    style: const TextStyle(
                                      color: AppColors.dropSet,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _summaryBox(String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Workout Session?'),
        content: Text(
          'Delete ${session.template?.name ?? 'Workout'} on ${session.workoutDate}? Analytics will be recalculated.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.push),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(workoutRepositoryProvider).deleteSession(session.id!);
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (context.mounted) Navigator.of(context).pop();
  }

  static String _fmt(double? w) {
    if (w == null) return '0';
    return w == w.roundToDouble() ? w.toInt().toString() : w.toString();
  }
}
