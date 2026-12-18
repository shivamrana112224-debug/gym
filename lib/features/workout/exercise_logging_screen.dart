import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_hero_image.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/workout_repository.dart';
import 'workout_complete_screen.dart';

class ExerciseLoggingScreen extends ConsumerStatefulWidget {
  const ExerciseLoggingScreen({
    super.key,
    required this.sessionId,
    required this.initialExerciseIndex,
  });

  final int sessionId;
  final int initialExerciseIndex;

  @override
  ConsumerState<ExerciseLoggingScreen> createState() =>
      _ExerciseLoggingScreenState();
}

class _ExerciseLoggingScreenState extends ConsumerState<ExerciseLoggingScreen> {
  late int _currentIndex;
  final GlobalKey<_ExerciseLogBodyState> _bodyKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialExerciseIndex;
  }

  @override
  Widget build(BuildContext context) {
    final sessionAsync = ref.watch(sessionByIdProvider(widget.sessionId));

    return sessionAsync.when(
      skipLoadingOnReload: true,
      loading: () =>
          const Scaffold(body: Center(child: CircularProgressIndicator())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: Center(child: Text('Error: $e')),
      ),
      data: (session) {
        if (session == null || session.exercises.isEmpty) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('No exercises found.')),
          );
        }

        final idx = _currentIndex.clamp(0, session.exercises.length - 1);
        final se = session.exercises[idx];
        final totalEx = session.exercises.length;

        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              ref.read(workoutDataVersionProvider.notifier).state++;
            }
          },
          child: Scaffold(
            backgroundColor: AppColors.background,
            appBar: AppBar(
              title: Text(
                '${session.template?.name ?? 'Workout'} • ${idx + 1} of $totalEx',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              centerTitle: true,
              actions: [
                IconButton(
                  tooltip: 'Exercise Guide & Form Tips',
                  icon: const Icon(Icons.more_horiz_rounded),
                  onPressed: () =>
                      _bodyKey.currentState?.showExerciseGuideSheet(),
                ),
              ],
            ),
            body: SafeArea(
              child: Column(
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: (idx + 1) / totalEx),
                    duration: AppMotion.effective(
                      context,
                      AppMotion.smallTransition,
                    ),
                    curve: AppMotion.easeOut,
                    builder: (context, val, _) {
                      return LinearProgressIndicator(
                        value: val,
                        minHeight: 2.5,
                        backgroundColor: AppColors.secondaryBackground,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.primaryOrange,
                        ),
                      );
                    },
                  ),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.effective(
                        context,
                        AppMotion.screenTransition,
                      ),
                      transitionBuilder: (child, anim) {
                        return FadeTransition(
                          opacity: anim,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0.04, 0),
                              end: Offset.zero,
                            ).animate(anim),
                            child: child,
                          ),
                        );
                      },
                      child: _ExerciseLogBody(
                        key: _bodyKey,
                        session: session,
                        sessionExercise: se,
                      ),
                    ),
                  ),
                  _buildBottomNav(context, session, idx, totalEx),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomNav(
    BuildContext context,
    WorkoutSession session,
    int idx,
    int totalEx,
  ) {
    final isLast = idx == totalEx - 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: AppColors.cardBackground,
        border: Border(top: BorderSide(color: AppColors.border, width: 0.8)),
      ),
      child: Row(
        children: [
          Expanded(
            child: PrimaryBlueButton(
              label: 'Prev',
              icon: Icons.chevron_left,
              isSecondary: true,
              height: 50,
              onPressed: idx > 0
                  ? () => setState(() => _currentIndex = idx - 1)
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 50,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await _bodyKey.currentState?.saveExplicitly();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.check_rounded, size: 17),
                label: const Text(
                  'Save',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: PrimaryBlueButton(
              label: isLast ? 'Finish' : 'Next',
              trailingIcon: isLast ? Icons.check : Icons.arrow_forward,
              height: 50,
              onPressed: () async {
                await _bodyKey.currentState?.saveAllForNavigation();
                if (!isLast) {
                  setState(() => _currentIndex = idx + 1);
                  return;
                }
                final fresh = await ref
                    .read(workoutRepositoryProvider)
                    .getSessionById(session.id!);
                if (fresh == null || !context.mounted) return;
                final allDone =
                    fresh.totalCompletedSets >= fresh.totalPrescribedSets;
                if (!allDone) {
                  final choice = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Save Workout?'),
                      content: Text(
                        '${fresh.totalCompletedSets} of ${fresh.totalPrescribedSets} working sets are completed. Save as partially completed?',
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
                }
                await ref
                    .read(workoutRepositoryProvider)
                    .completeSession(fresh.id!, asPartial: !allDone);
                ref.read(workoutDataVersionProvider.notifier).state++;
                if (!context.mounted) return;
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (_) => WorkoutCompleteScreen(sessionId: fresh.id!),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ExerciseLogBody extends ConsumerStatefulWidget {
  const _ExerciseLogBody({
    super.key,
    required this.session,
    required this.sessionExercise,
  });

  final WorkoutSession session;
  final SessionExercise sessionExercise;

  @override
  ConsumerState<_ExerciseLogBody> createState() => _ExerciseLogBodyState();
}

class _ExerciseLogBodyState extends ConsumerState<_ExerciseLogBody> {
  late List<WorkoutSet> _sets;
  late List<DropSetEntry> _dropSets;
  late WeightMeasurementType _weightType;
  bool _dropSetEnabled = false;
  bool _saving = false;
  PreviousExercisePerformance? _prev;
  OverloadFeedback? _overload;
  Future<void> _saveQueue = Future.value();

  void _enqueueSave(Future<void> Function() task) {
    _saveQueue = _saveQueue.then((_) => task()).catchError((_) {});
  }

  Future<void> saveExplicitly() async {
    final hapticsEnabled = ref.read(hapticsEnabledProvider).valueOrNull ?? true;
    await _saveAllExerciseData(hapticsEnabled, showSnackBar: true);
  }

  Future<void> saveAllForNavigation() async {
    final hapticsEnabled = ref.read(hapticsEnabledProvider).valueOrNull ?? true;
    await _saveAllExerciseData(hapticsEnabled, showSnackBar: false);
  }

  Future<void> _saveAllExerciseData(
    bool hapticsEnabled, {
    bool showSnackBar = true,
  }) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await _saveQueue;
      final repo = ref.read(workoutRepositoryProvider);
      final updatedSets = <WorkoutSet>[];
      var completedCount = 0;
      for (final s in _sets) {
        final hasData =
            (s.weight != null && s.weight! > 0) ||
            (s.reps != null && s.reps! > 0);
        if (hasData) completedCount++;
        final updated = s.copyWith(isCompleted: hasData);
        await repo.updateSet(updated);
        updatedSets.add(updated);
      }

      final updatedDropSets = <DropSetEntry>[];
      if (_dropSetEnabled) {
        for (final ds in _dropSets) {
          final hasDropData =
              (ds.weight != null && ds.weight! > 0) ||
              (ds.reps != null && ds.reps! > 0);
          final updatedDs = ds.copyWith(isCompleted: hasDropData);
          final saved = await repo.saveDropSet(
            updatedDs,
            allowAnyExercise: true,
          );
          updatedDropSets.add(saved);
        }
      } else {
        updatedDropSets.addAll(_dropSets);
      }

      if (hapticsEnabled) {
        await HapticFeedback.lightImpact();
      }

      if (!mounted) return;
      setState(() {
        _sets = updatedSets;
        _dropSets = updatedDropSets;
      });
      await _loadPreviousAndOverload();
      ref.invalidate(sessionByIdProvider(widget.session.id!));
      ref.read(workoutDataVersionProvider.notifier).state++;
      if (showSnackBar && mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.only(bottom: 12),
            duration: const Duration(seconds: 2),
            content: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppColors.border, width: 0.9),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.45),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      color: AppColors.success,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$completedCount of ${_sets.length} sets saved.',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void showExerciseGuideSheet() {
    final se = widget.sessionExercise;
    final ex = se.exercise;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: ListView(
            controller: scrollController,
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ex?.name ?? 'Exercise Guide',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ExerciseHeroImage(
                thumbnailAssetPath: ex?.assetPath ?? '',
                maxHeight: 190,
              ),
              const SizedBox(height: 14),
              if (ex != null && ex.notes.isNotEmpty) ...[
                const Row(
                  children: [
                    Icon(
                      Icons.lightbulb_outline_rounded,
                      size: 16,
                      color: AppColors.warningAmber,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Form Tips',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  ex.notes,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: _prev == null
                    ? const Text(
                        'No previous session recorded for this exercise.',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12.5,
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Last Session (${_prev!.workoutDate})',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_prev!.summaryText} (${_prev!.weightType.shortLabel})',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 12.5,
                            ),
                          ),
                          if (_overload != null &&
                              _overload!.status !=
                                  OverloadStatus.insufficientData) ...[
                            const SizedBox(height: 6),
                            Text(
                              '${_overload!.status.label}: ${_overload!.summary}',
                              style: const TextStyle(
                                color: AppColors.success,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (_overload!.suggestionText != null)
                              Text(
                                _overload!.suggestionText!,
                                style: const TextStyle(
                                  color: AppColors.limeAccent,
                                  fontSize: 12,
                                ),
                              ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _sets = List<WorkoutSet>.from(widget.sessionExercise.sets);
    _dropSets = List<DropSetEntry>.from(widget.sessionExercise.dropSets);
    _weightType = widget.sessionExercise.weightType;
    _dropSetEnabled = _dropSets.isNotEmpty;
    _loadPreviousAndOverload();
  }

  @override
  void didUpdateWidget(covariant _ExerciseLogBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sessionExercise.id != widget.sessionExercise.id) {
      _saveQueue = Future.value();
      _sets = List<WorkoutSet>.from(widget.sessionExercise.sets);
      _dropSets = List<DropSetEntry>.from(widget.sessionExercise.dropSets);
      _weightType = widget.sessionExercise.weightType;
      _dropSetEnabled = _dropSets.isNotEmpty;
      _prev = null;
      _overload = null;
      _loadPreviousAndOverload();
    }
  }

  Future<void> _loadPreviousAndOverload() async {
    final repo = ref.read(workoutRepositoryProvider);
    final analytics = ref.read(analyticsRepositoryProvider);
    final prev = await repo.getPreviousExercisePerformance(
      widget.sessionExercise.exerciseId,
      beforeDate: widget.session.workoutDate,
      excludeSessionId: widget.session.id,
    );
    final history = await analytics.getExerciseHistory(
      widget.sessionExercise.exerciseId,
    );
    final ex = widget.sessionExercise.exercise;
    OverloadFeedback? fb;
    if (ex != null && history.isNotEmpty) {
      fb = await analytics.evaluateExerciseOverload(
        ex,
        history,
        targetRepMax: widget.sessionExercise.repRangeMax,
      );
    }
    if (!mounted) return;
    setState(() {
      _prev = prev;
      _overload = fb;
    });
  }

  Future<void> _copyPreviousValues() async {
    final prev = _prev;
    if (prev == null || prev.sets.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No previous workout data to copy.')),
      );
      return;
    }
    final repo = ref.read(workoutRepositoryProvider);
    for (int i = 0; i < _sets.length; i++) {
      if (i < prev.sets.length) {
        final updated = _sets[i].copyWith(
          weight: prev.sets[i].weight,
          reps: prev.sets[i].reps,
        );
        _sets[i] = updated;
        await repo.updateSet(updated);
      }
    }
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (mounted) setState(() {});
  }

  Future<void> _toggleDropSet(bool enabled) async {
    final repo = ref.read(workoutRepositoryProvider);
    if (!enabled) {
      await repo.deleteDropSetsForExercise(widget.sessionExercise.id!);
      _dropSets = [];
      _dropSetEnabled = false;
    } else {
      _dropSetEnabled = true;
      if (_dropSets.isEmpty) {
        final created = await repo.saveDropSet(
          DropSetEntry(
            sessionExerciseId: widget.sessionExercise.id!,
            stageNumber: 1,
            weight: null,
            reps: null,
            isCompleted: false,
            createdAt: DateTime.now().toIso8601String(),
            updatedAt: DateTime.now().toIso8601String(),
          ),
          allowAnyExercise: true,
        );
        _dropSets = [created];
      }
    }
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (mounted) setState(() {});
  }

  Future<void> _addDropStage() async {
    final repo = ref.read(workoutRepositoryProvider);
    final nextStage = _dropSets.isEmpty ? 1 : _dropSets.last.stageNumber + 1;
    final created = await repo.saveDropSet(
      DropSetEntry(
        sessionExerciseId: widget.sessionExercise.id!,
        stageNumber: nextStage,
        weight: null,
        reps: null,
        isCompleted: false,
        createdAt: DateTime.now().toIso8601String(),
        updatedAt: DateTime.now().toIso8601String(),
      ),
      allowAnyExercise: true,
    );
    _dropSets.add(created);
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final se = widget.sessionExercise;
    final ex = se.exercise;
    final muscleList = <String>[
      if (ex != null) ex.primaryMuscle,
      if (ex != null) ...ex.secondaryMuscles,
    ];

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.85),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Hero(
                  tag: 'exercise_hero_${ex?.id ?? se.exerciseId}',
                  child: ExerciseThumbnail(
                    assetPath: ex?.assetPath ?? '',
                    customPath: ex?.customImagePath,
                    size: 82,
                    borderRadius: 12,
                  ),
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
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                height: 1.15,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: showExerciseGuideSheet,
                            borderRadius: BorderRadius.circular(16),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.info_outline_rounded,
                                color: AppColors.secondaryText,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.timer_outlined,
                            size: 13,
                            color: AppColors.secondaryText,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              '${se.prescribedSets} sets • ${se.repRangeMin}–${se.repRangeMax}${ex?.isUnilateral == true ? ' reps / leg' : ' reps'} • Rest ${se.restReference}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (muscleList.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (ex != null)
                              MuscleGroupChip(
                                label: ex.primaryMuscle,
                                isPrimary: true,
                              ),
                            if (ex != null)
                              ...ex.secondaryMuscles.map(
                                (m) => MuscleGroupChip(label: m),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.layers_outlined,
                        size: 16,
                        color: AppColors.secondaryText,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<WeightMeasurementType>(
                            value: _weightType,
                            dropdownColor: AppColors.cardBackground,
                            isExpanded: true,
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                            items: WeightMeasurementType.values
                                .map(
                                  (t) => DropdownMenuItem(
                                    value: t,
                                    child: Text(t.label),
                                  ),
                                )
                                .toList(),
                            onChanged: (val) async {
                              if (val == null) return;
                              setState(() => _weightType = val);
                              await ref
                                  .read(workoutRepositoryProvider)
                                  .updateSessionExerciseWeightType(se.id!, val);
                              ref
                                  .read(workoutDataVersionProvider.notifier)
                                  .state++;
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 42,
                child: OutlinedButton.icon(
                  onPressed: _copyPreviousValues,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _prev == null
                        ? AppColors.secondaryText
                        : AppColors.primaryOrange,
                    side: const BorderSide(color: AppColors.border),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.content_copy, size: 15),
                  label: const Text(
                    'Copy Previous',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.85),
            ),
            child: Column(
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 34,
                        child: Text(
                          'Set',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'Weight (kg)',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        flex: 4,
                        child: Text(
                          'Reps',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        flex: 2,
                        child: Text(
                          'Previous',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 6),
                      SizedBox(
                        width: 36,
                        child: Text(
                          'Spot',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ...List.generate(_sets.length, (i) {
                  final set = _sets[i];
                  final prevSet = (_prev != null && i < _prev!.sets.length)
                      ? _prev!.sets[i]
                      : null;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AnimatedSetRow(
                      key: ValueKey('set_${set.id ?? '${se.id}_$i'}'),
                      set: set,
                      previousSet: prevSet,
                      onChanged: (updated) {
                        final supportChanged =
                            _sets[i].hadSupport != updated.hadSupport;
                        if (supportChanged) {
                          setState(() => _sets[i] = updated);
                        } else {
                          _sets[i] = updated;
                        }
                        _enqueueSave(
                          () => ref
                              .read(workoutRepositoryProvider)
                              .updateSet(updated),
                        );
                      },
                    ),
                  );
                }),
                const Divider(height: 1, color: AppColors.border),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        InkWell(
                          onTap: () async {
                            final added = await ref
                                .read(workoutRepositoryProvider)
                                .addWorkingSet(se.id!);
                            setState(() => _sets.add(added));
                            ref
                                .read(workoutDataVersionProvider.notifier)
                                .state++;
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 4,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.add_rounded,
                                  size: 16,
                                  color: AppColors.primaryOrange,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Add Set',
                                  style: TextStyle(
                                    color: AppColors.primaryOrange,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_sets.length > 1) ...[
                          const SizedBox(width: 8),
                          InkWell(
                            onTap: () async {
                              await ref
                                  .read(workoutRepositoryProvider)
                                  .removeLastWorkingSet(se.id!);
                              setState(() => _sets.removeLast());
                              ref
                                  .read(workoutDataVersionProvider.notifier)
                                  .state++;
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Icon(
                                Icons.remove_circle_outline_rounded,
                                size: 16,
                                color: AppColors.secondaryText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.elevatedSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.border,
                          width: 0.75,
                        ),
                      ),
                      child: Text(
                        'Total: ${_sets.length} sets',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          AnimatedSize(
            duration: AppMotion.effective(context, AppMotion.smallTransition),
            curve: AppMotion.easeOut,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border, width: 0.85),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppColors.dropSet.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.layers_rounded,
                          size: 18,
                          color: AppColors.dropSet,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex?.dropSetEligible == true
                                  ? 'Drop Set (Recommended)'
                                  : 'Drop Set',
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Text(
                              'Perform on final working set (optional)',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _dropSetEnabled,
                        activeTrackColor: AppColors.dropSet,
                        onChanged: _toggleDropSet,
                      ),
                    ],
                  ),
                  if (_dropSetEnabled) ...[
                    const SizedBox(height: 8),
                    ...List.generate(_dropSets.length, (i) {
                      final ds = _dropSets[i];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: _DropSetRow(
                          entry: ds,
                          onChanged: (updated) {
                            _dropSets[i] = updated;
                            _enqueueSave(() async {
                              final saved = await ref
                                  .read(workoutRepositoryProvider)
                                  .saveDropSet(updated, allowAnyExercise: true);
                              if (i < _dropSets.length) {
                                _dropSets[i] = _dropSets[i].copyWith(
                                  id: saved.id,
                                  createdAt: saved.createdAt,
                                  updatedAt: saved.updatedAt,
                                );
                              }
                            });
                          },
                          onDelete: _dropSets.length > 1
                              ? () async {
                                  if (ds.id != null) {
                                    await ref
                                        .read(workoutRepositoryProvider)
                                        .deleteDropSet(ds.id!);
                                  }
                                  setState(() => _dropSets.removeAt(i));
                                  ref
                                      .read(workoutDataVersionProvider.notifier)
                                      .state++;
                                }
                              : null,
                        ),
                      );
                    }),
                    TextButton.icon(
                      onPressed: _addDropStage,
                      icon: const Icon(Icons.add, size: 15),
                      label: const Text('Add Drop Stage'),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: showExerciseGuideSheet,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border, width: 0.85),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.lightbulb_outline_rounded,
                    size: 19,
                    color: AppColors.warningAmber,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Exercise Guide & Form Tips',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: AppColors.secondaryText,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedSetRow extends StatefulWidget {
  const _AnimatedSetRow({
    super.key,
    required this.set,
    required this.previousSet,
    required this.onChanged,
  });

  final WorkoutSet set;
  final WorkoutSet? previousSet;
  final ValueChanged<WorkoutSet> onChanged;

  @override
  State<_AnimatedSetRow> createState() => _AnimatedSetRowState();
}

class _AnimatedSetRowState extends State<_AnimatedSetRow> {
  late TextEditingController _weightCtrl;
  late TextEditingController _repsCtrl;
  final FocusNode _weightFocus = FocusNode();
  final FocusNode _repsFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.set.weight != null ? _fmtWeight(widget.set.weight!) : '',
    );
    _repsCtrl = TextEditingController(
      text: widget.set.reps != null ? widget.set.reps.toString() : '',
    );
  }

  @override
  void didUpdateWidget(covariant _AnimatedSetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newW = widget.set.weight != null
        ? _fmtWeight(widget.set.weight!)
        : '';
    final newR = widget.set.reps != null ? widget.set.reps.toString() : '';
    if (!_weightFocus.hasFocus &&
        oldWidget.set.weight != widget.set.weight &&
        _weightCtrl.text != newW) {
      _weightCtrl.text = newW;
    }
    if (!_repsFocus.hasFocus &&
        oldWidget.set.reps != widget.set.reps &&
        _repsCtrl.text != newR) {
      _repsCtrl.text = newR;
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    _weightFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  static String _fmtWeight(double w) =>
      w == w.roundToDouble() ? w.toInt().toString() : w.toString();

  void _emitChange() {
    final wStr = _weightCtrl.text.trim();
    final rStr = _repsCtrl.text.trim();
    final w = wStr.isEmpty ? null : double.tryParse(wStr.replaceAll(',', '.'));
    final r = rStr.isEmpty ? null : int.tryParse(rStr);
    widget.onChanged(
      widget.set.copyWith(
        weight: w,
        clearWeight: wStr.isEmpty,
        reps: r,
        clearReps: rStr.isEmpty,
      ),
    );
  }

  bool get _improvedOverPrev {
    final prev = widget.previousSet;
    final w = widget.set.weight;
    final r = widget.set.reps;
    if (prev == null ||
        prev.weight == null ||
        prev.reps == null ||
        w == null ||
        r == null) {
      return false;
    }
    return w > prev.weight! || (w == prev.weight! && r > prev.reps!);
  }

  @override
  Widget build(BuildContext context) {
    final prevText =
        widget.previousSet != null &&
            widget.previousSet!.weight != null &&
            widget.previousSet!.reps != null
        ? '${_fmtWeight(widget.previousSet!.weight!)} × ${widget.previousSet!.reps}'
        : '—';

    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.set.isCompleted
                ? AppColors.success.withValues(alpha: 0.14)
                : AppColors.elevatedSurface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: widget.set.isCompleted
                  ? AppColors.success
                  : AppColors.border,
              width: widget.set.isCompleted ? 1.2 : 0.8,
            ),
          ),
          child: Text(
            '${widget.set.setNumber}',
            style: TextStyle(
              color: widget.set.isCompleted
                  ? AppColors.success
                  : AppColors.primaryText,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.inputBackground,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.border, width: 0.85),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    final cur =
                        double.tryParse(
                          _weightCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0.0;
                    final next = (cur - 2.5).clamp(0.0, 1000.0);
                    _weightCtrl.text = next == 0 ? '' : _fmtWeight(next);
                    _emitChange();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                    child: Icon(
                      Icons.remove,
                      size: 13,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _weightCtrl,
                    focusNode: _weightFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                        RegExp(r'^\d*[.,]?\d*'),
                      ),
                    ],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      hintText: '0.0',
                      hintStyle: TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (_) => _emitChange(),
                  ),
                ),
                InkWell(
                  onTap: () {
                    final cur =
                        double.tryParse(
                          _weightCtrl.text.trim().replaceAll(',', '.'),
                        ) ??
                        0.0;
                    final next = (cur + 2.5).clamp(0.0, 1000.0);
                    _weightCtrl.text = _fmtWeight(next);
                    _emitChange();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                    child: Icon(
                      Icons.add,
                      size: 13,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 4,
          child: Container(
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.inputBackground,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.border, width: 0.85),
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: () {
                    final cur = int.tryParse(_repsCtrl.text.trim()) ?? 0;
                    final next = (cur - 1).clamp(0, 500);
                    _repsCtrl.text = next == 0 ? '' : '$next';
                    _emitChange();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                    child: Icon(
                      Icons.remove,
                      size: 13,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _repsCtrl,
                    focusNode: _repsFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: const InputDecoration(
                      hintText: '0',
                      hintStyle: TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 13,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: (_) => _emitChange(),
                  ),
                ),
                InkWell(
                  onTap: () {
                    final cur = int.tryParse(_repsCtrl.text.trim()) ?? 0;
                    final next = (cur + 1).clamp(0, 500);
                    _repsCtrl.text = '$next';
                    _emitChange();
                  },
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                    child: Icon(
                      Icons.add,
                      size: 13,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          flex: 2,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_improvedOverPrev) ...[
                const Icon(
                  Icons.arrow_upward,
                  size: 11,
                  color: AppColors.success,
                ),
                const SizedBox(width: 1),
              ],
              Flexible(
                child: Text(
                  prevText,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _improvedOverPrev
                        ? AppColors.success
                        : AppColors.secondaryText,
                    fontSize: 11,
                    fontWeight: _improvedOverPrev
                        ? FontWeight.w600
                        : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Tooltip(
          message: widget.set.hadSupport
              ? 'Spotter / Support used'
              : 'Tap if you had support (Spotter)',
          child: InkWell(
            onTap: () {
              widget.onChanged(
                widget.set.copyWith(hadSupport: !widget.set.hadSupport),
              );
            },
            borderRadius: BorderRadius.circular(9),
            child: AnimatedContainer(
              duration: AppMotion.effective(context, AppMotion.smallTransition),
              width: 36,
              height: 34,
              decoration: BoxDecoration(
                color: widget.set.hadSupport
                    ? AppColors.primaryOrange.withValues(alpha: 0.16)
                    : AppColors.inputBackground,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: widget.set.hadSupport
                      ? AppColors.primaryOrange
                      : AppColors.border,
                  width: widget.set.hadSupport ? 1.2 : 0.85,
                ),
              ),
              child: Icon(
                widget.set.hadSupport
                    ? Icons.people_rounded
                    : Icons.people_outline_rounded,
                size: 17,
                color: widget.set.hadSupport
                    ? AppColors.primaryOrange
                    : AppColors.secondaryText,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DropSetRow extends StatefulWidget {
  const _DropSetRow({
    required this.entry,
    required this.onChanged,
    this.onDelete,
  });

  final DropSetEntry entry;
  final ValueChanged<DropSetEntry> onChanged;
  final VoidCallback? onDelete;

  @override
  State<_DropSetRow> createState() => _DropSetRowState();
}

class _DropSetRowState extends State<_DropSetRow> {
  late TextEditingController _weightCtrl;
  late TextEditingController _repsCtrl;
  final FocusNode _weightFocus = FocusNode();
  final FocusNode _repsFocus = FocusNode();

  static String _fmtWeight(double w) =>
      w == w.roundToDouble() ? w.toInt().toString() : w.toString();

  void _emitChange() {
    final e = widget.entry;
    final wStr = _weightCtrl.text.trim();
    final rStr = _repsCtrl.text.trim();
    widget.onChanged(
      DropSetEntry(
        id: e.id,
        sessionExerciseId: e.sessionExerciseId,
        stageNumber: e.stageNumber,
        weight: wStr.isEmpty
            ? null
            : double.tryParse(wStr.replaceAll(',', '.')),
        reps: rStr.isEmpty ? null : int.tryParse(rStr),
        isCompleted: e.isCompleted,
        createdAt: e.createdAt,
        updatedAt: e.updatedAt,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _weightCtrl = TextEditingController(
      text: widget.entry.weight != null ? _fmtWeight(widget.entry.weight!) : '',
    );
    _repsCtrl = TextEditingController(
      text: widget.entry.reps != null ? '${widget.entry.reps}' : '',
    );
  }

  @override
  void didUpdateWidget(covariant _DropSetRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final newW = widget.entry.weight != null
        ? _fmtWeight(widget.entry.weight!)
        : '';
    final newR = widget.entry.reps != null ? '${widget.entry.reps}' : '';
    if (!_weightFocus.hasFocus &&
        oldWidget.entry.weight != widget.entry.weight &&
        _weightCtrl.text != newW) {
      _weightCtrl.text = newW;
    }
    if (!_repsFocus.hasFocus &&
        oldWidget.entry.reps != widget.entry.reps &&
        _repsCtrl.text != newR) {
      _repsCtrl.text = newR;
    }
  }

  @override
  void dispose() {
    _weightCtrl.dispose();
    _repsCtrl.dispose();
    _weightFocus.dispose();
    _repsFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 36,
          child: Text(
            'D${widget.entry.stageNumber}',
            style: const TextStyle(
              color: AppColors.dropSet,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: _weightCtrl,
            focusNode: _weightFocus,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
            ],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(
              hintText: 'kg',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
            onChanged: (_) => _emitChange(),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: _repsCtrl,
            focusNode: _repsFocus,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            decoration: const InputDecoration(
              hintText: 'reps',
              isDense: true,
              contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            ),
            onChanged: (_) => _emitChange(),
          ),
        ),
        if (widget.onDelete != null)
          IconButton(
            onPressed: widget.onDelete,
            icon: const Icon(
              Icons.close,
              size: 17,
              color: AppColors.secondaryText,
            ),
          ),
      ],
    );
  }
}
