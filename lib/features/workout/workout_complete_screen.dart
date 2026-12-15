import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../history/session_detail_screen.dart';

class WorkoutCompleteScreen extends ConsumerStatefulWidget {
  const WorkoutCompleteScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<WorkoutCompleteScreen> createState() =>
      _WorkoutCompleteScreenState();
}

class _WorkoutCompleteScreenState extends ConsumerState<WorkoutCompleteScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _celebrationController;

  @override
  void initState() {
    super.initState();
    _celebrationController = AnimationController(
      vsync: this,
      duration: AppMotion.celebration,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
        _celebrationController.forward();
      } else {
        _celebrationController.value = 1.0;
      }
    });
  }

  @override
  void dispose() {
    _celebrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(sessionByIdProvider(widget.sessionId));

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: sessionAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (session) {
            if (session == null) {
              return const Center(child: Text('Session not found.'));
            }
            final repo = ref.watch(workoutRepositoryProvider);

            return FutureBuilder<WorkoutSession?>(
              future: repo.getPreviousEquivalentSession(
                session.templateId,
                beforeDate: session.workoutDate,
                excludeSessionId: session.id,
              ),
              builder: (context, prevSnap) {
                final prev = prevSnap.data;
                final isFull = session.status == SessionStatus.completed;
                final volDelta = prev != null
                    ? session.totalVolume - prev.totalVolume
                    : null;
                final hasPr =
                    prev != null &&
                    session.totalVolume > prev.totalVolume &&
                    isFull;

                return Stack(
                  children: [
                    if (isFull)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: AnimatedBuilder(
                            animation: _celebrationController,
                            builder: (context, _) {
                              if (_celebrationController.value >= 1.0) {
                                return const SizedBox.shrink();
                              }
                              return CustomPaint(
                                painter: _ConfettiPainter(
                                  progress: _celebrationController.value,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        children: [
                          const Spacer(),
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0.4, end: 1.0),
                            duration: AppMotion.effective(
                              context,
                              const Duration(milliseconds: 500),
                            ),
                            curve: AppMotion.spring,
                            builder: (context, scale, child) {
                              return Transform.scale(
                                scale: scale,
                                child: child,
                              );
                            },
                            child: Container(
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(
                                color:
                                    (isFull
                                            ? AppColors.success
                                            : AppColors.warningAmber)
                                        .withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                isFull ? Icons.check_circle : Icons.timelapse,
                                color: isFull
                                    ? AppColors.success
                                    : AppColors.warningAmber,
                                size: 46,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            isFull
                                ? 'Workout Complete!'
                                : 'Partial Workout Saved',
                            style: Theme.of(context).textTheme.headlineMedium,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${session.template?.name ?? 'Workout'} • ${session.workoutDate}',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 14,
                            ),
                          ),
                          if (hasPr) ...[
                            const SizedBox(height: 10),
                            TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.7, end: 1.0),
                              duration: AppMotion.effective(
                                context,
                                const Duration(milliseconds: 550),
                              ),
                              curve: AppMotion.spring,
                              builder: (context, s, child) {
                                return Transform.scale(scale: s, child: child);
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.warningAmber.withValues(
                                    alpha: 0.16,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.emoji_events,
                                      size: 16,
                                      color: AppColors.warningAmber,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'New Volume Milestone!',
                                      style: TextStyle(
                                        color: AppColors.warningAmber,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          GridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 1.75,
                            children: [
                              StaggeredFadeSlide(
                                index: 0,
                                child: _metricTile(
                                  'Exercises',
                                  '${session.completedExercisesCount}/${session.exercises.length}',
                                ),
                              ),
                              StaggeredFadeSlide(
                                index: 1,
                                child: _animatedCountTile(
                                  'Working Sets',
                                  session.totalCompletedSets,
                                  suffix: '/${session.totalPrescribedSets}',
                                ),
                              ),
                              StaggeredFadeSlide(
                                index: 2,
                                child: _animatedCountTile(
                                  'Total Reps',
                                  session.totalReps,
                                ),
                              ),
                              StaggeredFadeSlide(
                                index: 3,
                                child: _animatedCountTile(
                                  'Drop Sets',
                                  session.totalCompletedDropSets,
                                ),
                              ),
                              StaggeredFadeSlide(
                                index: 4,
                                child: _animatedCountTile(
                                  'Volume',
                                  session.totalVolume.round(),
                                  suffix: ' kg',
                                ),
                              ),
                              StaggeredFadeSlide(
                                index: 5,
                                child: _metricTile(
                                  'vs Previous',
                                  volDelta == null
                                      ? 'First session'
                                      : '${volDelta >= 0 ? '+' : ''}${volDelta.round()} kg',
                                ),
                              ),
                            ],
                          ),
                          const Spacer(),
                          PrimaryBlueButton(
                            label: 'View Session Details',
                            onPressed: () {
                              Navigator.of(context).pushReplacement(
                                MaterialPageRoute(
                                  builder: (_) => SessionDetailScreen(
                                    sessionId: session.id!,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 10),
                          PrimaryBlueButton(
                            label: 'Back to Today',
                            isSecondary: true,
                            onPressed: () {
                              ref.read(bottomTabIndexProvider.notifier).state =
                                  0;
                              Navigator.of(
                                context,
                              ).popUntil((route) => route.isFirst);
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _animatedCountTile(String label, int target, {String suffix = ''}) {
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: target),
      duration: AppMotion.effective(context, const Duration(milliseconds: 550)),
      curve: AppMotion.easeOut,
      builder: (context, val, _) => _metricTile(label, '$val$suffix'),
    );
  }

  Widget _metricTile(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(42);
    const colors = [
      AppColors.primaryOrange,
      AppColors.success,
      AppColors.limeAccent,
      AppColors.warningAmber,
      AppColors.dropSet,
    ];
    final paint = Paint();
    final opacity = (1.0 - progress).clamp(0.0, 1.0);

    for (int i = 0; i < 28; i++) {
      final startX = size.width * rnd.nextDouble();
      final startY = size.height * 0.15 + rnd.nextDouble() * 80;
      final dx = (rnd.nextDouble() - 0.5) * 140 * progress;
      final dy = (140 + rnd.nextDouble() * 200) * progress;
      paint.color = colors[i % colors.length].withValues(alpha: opacity * 0.85);
      canvas.drawCircle(Offset(startX + dx, startY + dy), 3.0 + (i % 3), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
