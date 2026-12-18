import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../core/widgets/session_status_chip.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../workout/daily_workout_screen.dart';
import '../workout/exercise_logging_screen.dart';

class SessionDetailScreen extends ConsumerWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  String _anatomyForSession(WorkoutSession s) {
    final weekday = s.template?.weekday;
    switch (weekday) {
      case DateTime.monday:
        return 'assets/muscles/push_chest.png';
      case DateTime.tuesday:
        return 'assets/muscles/pull_lats.png';
      case DateTime.wednesday:
        return 'assets/muscles/legs_quads.png';
      case DateTime.thursday:
        return 'assets/muscles/push_upper_chest.png';
      case DateTime.friday:
        return 'assets/muscles/pull_back.png';
      case DateTime.saturday:
        return 'assets/muscles/legs_glutes.png';
      default:
        final cat = s.template?.category ?? WorkoutCategory.rest;
        switch (cat) {
          case WorkoutCategory.push:
            return 'assets/muscles/push_chest.png';
          case WorkoutCategory.pull:
            return 'assets/muscles/pull_lats.png';
          case WorkoutCategory.legs:
            return 'assets/muscles/legs_quads.png';
          case WorkoutCategory.rest:
            return 'assets/muscles/rest_recovery.png';
        }
    }
  }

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

        final parsedDate = DateTime.tryParse(session.workoutDate);
        final dateLabel = parsedDate != null
            ? DateFormat('EEE, MMM d, yyyy').format(parsedDate)
            : session.workoutDate;
        final totalPrescribed = session.totalPrescribedSets;
        final totalCompleted = session.totalCompletedSets;
        final pct = totalPrescribed > 0
            ? ((totalCompleted / totalPrescribed) * 100).clamp(0, 100).round()
            : 0;
        final volStr = NumberFormat(
          '#,###',
        ).format(session.totalVolume.round());

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Workout Summary'),
            actions: [
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_horiz_rounded),
                color: AppColors.cardBackground,
                onSelected: (value) {
                  if (value == 'edit') {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            DailyWorkoutScreen(sessionId: session.id!),
                      ),
                    );
                  } else if (value == 'delete') {
                    _confirmDelete(context, ref, session);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Edit Session'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: AppColors.push,
                        ),
                        SizedBox(width: 10),
                        Text(
                          'Delete Session',
                          style: TextStyle(color: AppColors.push),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Container(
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
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              width: 66,
                              height: 66,
                              color: AppColors.background,
                              child: Image.asset(
                                _anatomyForSession(session),
                                fit: BoxFit.contain,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  session.template?.name ?? 'Workout',
                                  style: const TextStyle(
                                    color: AppColors.primaryText,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_outlined,
                                      size: 13,
                                      color: AppColors.secondaryText,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        dateLabel,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: AppColors.secondaryText,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                SessionStatusChip.fromSession(
                                  status: session.status,
                                  completedSets: session.totalCompletedSets,
                                  completedDropSets:
                                      session.totalCompletedDropSets,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Divider(height: 1, color: AppColors.border),
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          children: [
                            Expanded(
                              child: _summaryStat(
                                icon: Icons.fitness_center_rounded,
                                value:
                                    '${session.completedExercisesCount}/${session.exercises.length}',
                                label: 'Exercises',
                              ),
                            ),
                            const VerticalDivider(
                              width: 1,
                              thickness: 0.8,
                              color: AppColors.border,
                            ),
                            Expanded(
                              child: _summaryStat(
                                icon: Icons.layers_rounded,
                                value: '$totalCompleted/$totalPrescribed',
                                label: 'Working Sets',
                              ),
                            ),
                            const VerticalDivider(
                              width: 1,
                              thickness: 0.8,
                              color: AppColors.border,
                            ),
                            Expanded(
                              child: _summaryStat(
                                icon: Icons.trending_up_rounded,
                                value: '$volStr kg',
                                label: 'Training Volume',
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: (pct / 100).clamp(0.0, 1.0),
                          minHeight: 7,
                          backgroundColor: AppColors.elevatedSurface,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.success,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$pct% workout completed',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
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
                            Icons.fitness_center_rounded,
                            size: 18,
                            color: AppColors.primaryOrange,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Exercise Breakdown',
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${session.exercises.length} exercises',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ...List.generate(session.exercises.length, (i) {
                        final se = session.exercises[i];
                        final ex = se.exercise;
                        final completedSets = se.sets
                            .where((s) => s.isCompleted)
                            .toList();
                        final completedDrops = se.dropSets
                            .where((d) => d.isCompleted)
                            .toList();
                        final numLabel = (i + 1).toString().padLeft(2, '0');

                        return Padding(
                          padding: EdgeInsets.only(
                            bottom: i == session.exercises.length - 1 ? 0 : 10,
                          ),
                          child: InkWell(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ExerciseLoggingScreen(
                                    sessionId: session.id!,
                                    initialExerciseIndex: i,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryBackground,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.border,
                                  width: 0.8,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      ExerciseThumbnail(
                                        assetPath: ex?.assetPath ?? '',
                                        customPath: ex?.customImagePath,
                                        size: 52,
                                        borderRadius: 10,
                                      ),
                                      const SizedBox(width: 10),
                                      Text(
                                        numLabel,
                                        style: const TextStyle(
                                          color: AppColors.primaryOrange,
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ex?.name ?? 'Exercise',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.primaryText,
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${completedSets.length} working sets • ${se.weightType.label}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.secondaryText,
                                                fontSize: 11.5,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      if (se.isExerciseCompleted)
                                        const Icon(
                                          Icons.check_circle_outline_rounded,
                                          size: 20,
                                          color: AppColors.success,
                                        ),
                                      const SizedBox(width: 2),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        size: 18,
                                        color: AppColors.secondaryText,
                                      ),
                                    ],
                                  ),
                                  if (completedSets.isNotEmpty) ...[
                                    const SizedBox(height: 8),
                                    _buildSetPills(completedSets),
                                  ] else ...[
                                    const SizedBox(height: 6),
                                    const Text(
                                      'No completed sets',
                                      style: TextStyle(
                                        color: AppColors.mutedText,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                  if (completedDrops.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 7,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.dropSet.withValues(
                                          alpha: 0.16,
                                        ),
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: AppColors.dropSet.withValues(
                                            alpha: 0.38,
                                          ),
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.layers_rounded,
                                            size: 15,
                                            color: AppColors.dropSet,
                                          ),
                                          const SizedBox(width: 6),
                                          const Text(
                                            'Drop Set',
                                            style: TextStyle(
                                              color: AppColors.dropSet,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const Spacer(),
                                          Flexible(
                                            child: Text(
                                              completedDrops
                                                  .map(
                                                    (d) =>
                                                        '${_fmt(d.weight)} kg × ${d.reps ?? 0}',
                                                  )
                                                  .join(' → '),
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.primaryText,
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSetPills(List<WorkoutSet> sets) {
    final rows = <Widget>[];
    for (var i = 0; i < sets.length; i += 3) {
      final chunk = sets.sublist(
        i,
        (i + 3) > sets.length ? sets.length : (i + 3),
      );
      if (rows.isNotEmpty) rows.add(const SizedBox(height: 6));
      rows.add(
        Row(
          children: List.generate(chunk.length, (j) {
            final s = chunk[j];
            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: j < chunk.length - 1 ? 6 : 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.border, width: 0.75),
                  ),
                  child: Column(
                    children: [
                      Text(
                        'SET ${s.setNumber}',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_fmt(s.weight)} kg × ${s.reps ?? 0}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ),
      );
    }
    return Column(children: rows);
  }

  Widget _summaryStat({
    required IconData icon,
    required String value,
    required String label,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 15, color: AppColors.primaryOrange),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 11),
        ),
      ],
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
