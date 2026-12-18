import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_hero_image.dart';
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
                        key: ValueKey('se_${se.id}'),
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
              height: 52,
              onPressed: idx > 0
                  ? () => setState(() => _currentIndex = idx - 1)
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: PrimaryBlueButton(
              label: isLast ? 'Finish Workout' : 'Next Exercise',
              trailingIcon: isLast ? Icons.check : Icons.arrow_forward,
              height: 52,
              onPressed: () async {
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

  Future<void> _saveAllExerciseData(bool hapticsEnabled) async {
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
      ref.read(workoutDataVersionProvider.notifier).state++;
      if (!mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved! $completedCount of ${_sets.length} sets recorded.',
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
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
    final hapticsEnabled =
        ref.watch(hapticsEnabledProvider).valueOrNull ?? true;
    final heroMaxHeight = (MediaQuery.of(context).size.height * 0.24).clamp(
      176.0,
      212.0,
    );

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        children: [
          Hero(
            tag: 'exercise_hero_${ex?.id ?? se.exerciseId}',
            child: ExerciseHeroImage(
              thumbnailAssetPath: ex?.assetPath ?? '',
              maxHeight: heroMaxHeight,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ex?.name ?? 'Exercise',
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Target: ${se.prescribedSets} sets × ${se.repRangeMin}–${se.repRangeMax}${ex?.isUnilateral == true ? ' reps / leg' : ' reps'} • Rest ${se.restReference}',
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (ex != null)
                MuscleGroupChip(label: ex.primaryMuscle, isPrimary: true),
              if (ex != null)
                ...ex.secondaryMuscles.map((m) => MuscleGroupChip(label: m)),
              if (ex?.dropSetEligible == true) CategoryBadge.dropSet(),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 42,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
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
                        ref.read(workoutDataVersionProvider.notifier).state++;
                      },
                    ),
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
                    'Copy Prev',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    'Set',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Weight (kg)',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: Text(
                    'Reps',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: Text(
                    'Previous',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                SizedBox(
                  width: 68,
                  child: Text(
                    'Support',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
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
                    () =>
                        ref.read(workoutRepositoryProvider).updateSet(updated),
                  );
                },
              ),
            );
          }),
          Row(
            children: [
              TextButton.icon(
                onPressed: () async {
                  final added = await ref
                      .read(workoutRepositoryProvider)
                      .addWorkingSet(se.id!);
                  setState(() => _sets.add(added));
                  ref.read(workoutDataVersionProvider.notifier).state++;
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Set', style: TextStyle(fontSize: 12)),
              ),
              if (_sets.length > 1)
                TextButton.icon(
                  onPressed: () async {
                    await ref
                        .read(workoutRepositoryProvider)
                        .removeLastWorkingSet(se.id!);
                    setState(() => _sets.removeLast());
                    ref.read(workoutDataVersionProvider.notifier).state++;
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.secondaryText,
                  ),
                  icon: const Icon(Icons.remove, size: 16),
                  label: const Text(
                    'Remove Set',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedSize(
            duration: AppMotion.effective(context, AppMotion.smallTransition),
            curve: AppMotion.easeOut,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dropSet.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.dropSet.withValues(alpha: 0.28),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ex?.dropSetEligible == true
                                  ? 'Drop Set (Recommended — Optional)'
                                  : 'Drop Set (Optional)',
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const Text(
                              'Perform occasionally on final working set',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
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
          const SizedBox(height: 12),
          PrimaryBlueButton(
            label: _saving ? 'Saving...' : 'Save Exercise',
            icon: Icons.check_circle_outline_rounded,
            height: 48,
            onPressed: _saving
                ? null
                : () => _saveAllExerciseData(hapticsEnabled),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border, width: 0.75),
            ),
            child: _prev == null
                ? const Row(
                    children: [
                      Icon(
                        Icons.history,
                        size: 14,
                        color: AppColors.secondaryText,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'No previous workout recorded for this exercise.',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.history,
                            size: 14,
                            color: AppColors.primaryOrange,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Last Session (${_prev!.workoutDate})',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_prev!.summaryText} (${_prev!.weightType.shortLabel})',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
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
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (_overload!.suggestionText != null)
                          Text(
                            _overload!.suggestionText!,
                            style: const TextStyle(
                              color: AppColors.limeAccent,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ],
                  ),
          ),
          if (ex != null && ex.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border, width: 0.75),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline,
                    size: 16,
                    color: AppColors.warningAmber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Form Tip',
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ex.notes,
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AnimatedSetRow extends StatefulWidget {
  const _AnimatedSetRow({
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

    return AnimatedContainer(
      duration: AppMotion.effective(context, AppMotion.smallTransition),
      curve: AppMotion.easeOut,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: widget.set.isCompleted
            ? AppColors.success.withValues(alpha: 0.14)
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: widget.set.isCompleted
              ? AppColors.success.withValues(alpha: 0.45)
              : AppColors.border,
          width: 0.85,
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              '${widget.set.setNumber}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: TextField(
              controller: _weightCtrl,
              focusNode: _weightFocus,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
              ],
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
              decoration: const InputDecoration(
                hintText: '0.0',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 9,
                ),
              ),
              onChanged: (_) => _emitChange(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 2,
            child: TextField(
              controller: _repsCtrl,
              focusNode: _repsFocus,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
              decoration: const InputDecoration(
                hintText: '0',
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 9,
                ),
              ),
              onChanged: (_) => _emitChange(),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            flex: 3,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_improvedOverPrev) ...[
                  const Icon(
                    Icons.arrow_upward,
                    size: 12,
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 2),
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
                      fontSize: 12,
                      fontWeight: _improvedOverPrev
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
              borderRadius: BorderRadius.circular(10),
              child: AnimatedContainer(
                duration: AppMotion.effective(
                  context,
                  AppMotion.smallTransition,
                ),
                width: 68,
                height: 32,
                decoration: BoxDecoration(
                  color: widget.set.hadSupport
                      ? AppColors.primaryOrange.withValues(alpha: 0.18)
                      : AppColors.inputBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: widget.set.hadSupport
                        ? AppColors.primaryOrange
                        : AppColors.border,
                    width: 1,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      widget.set.hadSupport
                          ? Icons.people_rounded
                          : Icons.people_outline_rounded,
                      size: 13,
                      color: widget.set.hadSupport
                          ? AppColors.primaryOrange
                          : AppColors.mutedText,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        widget.set.hadSupport ? 'Spotted' : 'Support',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: widget.set.hadSupport
                              ? AppColors.primaryOrange
                              : AppColors.secondaryText,
                          fontSize: 10,
                          fontWeight: widget.set.hadSupport
                              ? FontWeight.w700
                              : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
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
