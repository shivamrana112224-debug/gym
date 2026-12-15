import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/workout_repository.dart';
import 'exercise_logging_screen.dart';
import 'workout_complete_screen.dart';

class DailyWorkoutScreen extends ConsumerWidget {
  const DailyWorkoutScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionAsync = ref.watch(sessionByIdProvider(sessionId));

    return sessionAsync.when(
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error loading workout: $e')),
      ),
      data: (session) {
        if (session == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Session not found.')),
          );
        }

        final template = session.template;
        final ratio = session.completionRatio;
        final percent = (ratio * 100).round();

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(template?.name ?? 'Workout'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Text(
                    '${session.totalCompletedSets}/${session.totalPrescribedSets} sets',
                    style: const TextStyle(
                      color: AppColors.secondaryBlue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (template != null)
                        Text(
                          '${template.targetMuscles} • ${session.workoutDate}',
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 13,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${session.completedExercisesCount}/${session.exercises.length} exercises complete',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                          Text(
                            '$percent%',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 7,
                          backgroundColor: AppColors.secondaryBackground,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.primaryBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: session.exercises.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final se = session.exercises[index];
                      return _ExerciseSessionCard(
                        session: session,
                        sessionExercise: se,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ExerciseLoggingScreen(
                                sessionId: session.id!,
                                initialExerciseIndex: index,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  child: PrimaryBlueButton(
                    label:
                        session.totalCompletedSets >=
                            session.totalPrescribedSets
                        ? 'Finish Workout'
                        : 'Complete / Save Workout',
                    icon: Icons.check_circle_outline,
                    onPressed: () => _handleFinish(context, ref, session),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleFinish(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final allDone = session.totalCompletedSets >= session.totalPrescribedSets;
    bool asPartial = !allDone;

    if (!allDone) {
      final choice = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Save Workout?'),
          content: Text(
            'You completed ${session.totalCompletedSets} of ${session.totalPrescribedSets} working sets. Save as partially completed or continue logging?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'cancel'),
              child: const Text('Keep Logging'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, 'partial'),
              child: const Text('Save Partial'),
            ),
          ],
        ),
      );
      if (choice != 'partial') return;
      asPartial = true;
    }

    final repo = ref.read(workoutRepositoryProvider);
    await repo.completeSession(session.id!, asPartial: asPartial);
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (!context.mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => WorkoutCompleteScreen(sessionId: session.id!),
      ),
    );
  }
}

class _ExerciseSessionCard extends ConsumerWidget {
  const _ExerciseSessionCard({
    required this.session,
    required this.sessionExercise,
    required this.onTap,
  });

  final WorkoutSession session;
  final SessionExercise sessionExercise;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ex = sessionExercise.exercise;
    final repo = ref.watch(workoutRepositoryProvider);

    return FutureBuilder<PreviousExercisePerformance?>(
      future: repo.getPreviousExercisePerformance(
        sessionExercise.exerciseId,
        beforeDate: session.workoutDate,
        excludeSessionId: session.id,
      ),
      builder: (context, snapshot) {
        final prev = snapshot.data;
        final isDone = sessionExercise.isExerciseCompleted;

        return InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDone
                    ? AppColors.success.withValues(alpha: 0.6)
                    : AppColors.border,
              ),
            ),
            child: Row(
              children: [
                ExerciseThumbnail(assetPath: ex?.assetPath ?? '', size: 60),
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
                          if (isDone)
                            const Icon(
                              Icons.check_circle,
                              color: AppColors.success,
                              size: 20,
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${sessionExercise.prescribedSets} sets × ${sessionExercise.repRangeMin}–${sessionExercise.repRangeMax}${ex?.isUnilateral == true ? ' / leg' : ' reps'}',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                          if (ex?.dropSetEligible == true)
                            CategoryBadge.dropSet(),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        prev == null
                            ? 'Prev: No previous session'
                            : 'Prev (${prev.workoutDate}): ${prev.summaryText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.secondaryBlue,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${sessionExercise.completedSetsCount}/${sessionExercise.prescribedSets}',
                      style: TextStyle(
                        color: isDone
                            ? AppColors.success
                            : AppColors.primaryText,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Icon(
                      Icons.chevron_right,
                      color: AppColors.secondaryText,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
