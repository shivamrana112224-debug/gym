import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/exercise.dart';
import '../../data/models/workout_plan_models.dart';

class EditPlanDaysScreen extends ConsumerWidget {
  const EditPlanDaysScreen({super.key, required this.planId});

  final int planId;

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(allPlansProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Customize Workout Days')),
      body: SafeArea(
        child: plansAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (plans) {
            final plan = plans.where((p) => p.id == planId).firstOrNull;
            if (plan == null) {
              return const Center(child: Text('Plan not found.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: plan.days.length,
              itemBuilder: (context, i) {
                final day = plan.days[i];
                final wdName = _weekdays[(day.weekday - 1).clamp(0, 6)];
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListTile(
                    title: Text(
                      '$wdName — ${day.name}',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      day.isRestDay
                          ? 'Rest Day'
                          : '${day.exercises.length} exercises · ${day.totalSets} sets · ${day.targetMuscles}',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: AppColors.secondaryText,
                    ),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            EditWorkoutDayScreen(planId: planId, day: day),
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class EditWorkoutDayScreen extends ConsumerStatefulWidget {
  const EditWorkoutDayScreen({
    super.key,
    required this.planId,
    required this.day,
  });

  final int planId;
  final WorkoutDay day;

  @override
  ConsumerState<EditWorkoutDayScreen> createState() =>
      _EditWorkoutDayScreenState();
}

class _EditWorkoutDayScreenState extends ConsumerState<EditWorkoutDayScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _subtitleCtrl;
  late final TextEditingController _musclesCtrl;
  late String _category;
  late bool _isRest;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.day.name);
    _subtitleCtrl = TextEditingController(text: widget.day.subtitle);
    _musclesCtrl = TextEditingController(text: widget.day.targetMuscles);
    _category = widget.day.category;
    _isRest = widget.day.isRestDay;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _subtitleCtrl.dispose();
    _musclesCtrl.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.read(planDataVersionProvider.notifier).state++;
    ref.read(workoutDataVersionProvider.notifier).state++;
  }

  Future<void> _saveDayHeader() async {
    await ref
        .read(planRepositoryProvider)
        .updateWorkoutDay(
          dayId: widget.day.id,
          name: _nameCtrl.text.trim().isEmpty
              ? widget.day.name
              : _nameCtrl.text.trim(),
          subtitle: _subtitleCtrl.text.trim(),
          category: _category,
          targetMuscles: _musclesCtrl.text.trim(),
          isRestDay: _isRest,
        );
    _refresh();
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Workout day updated.')));
    }
  }

  Future<void> _addExerciseSheet() async {
    final exercises = await ref.read(planRepositoryProvider).getExercises();
    if (!mounted) return;
    final picked = await showModalBottomSheet<Exercise>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        builder: (_, scrollCtrl) => Column(
          children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Add Exercise to Day',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                controller: scrollCtrl,
                itemCount: exercises.length,
                itemBuilder: (_, i) {
                  final ex = exercises[i];
                  return ListTile(
                    leading: ExerciseThumbnail(
                      assetPath: ex.assetPath,
                      customPath: ex.customThumbnailPath,
                      size: 40,
                    ),
                    title: Text(ex.name),
                    subtitle: Text(
                      '${ex.primaryMuscle} · ${ex.defaultSets}×${ex.defaultRepMin}–${ex.defaultRepMax}',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, ex),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await ref
        .read(planRepositoryProvider)
        .addExerciseToDay(dayId: widget.day.id, exercise: picked);
    _refresh();
  }

  Future<void> _editTargetsDialog(PlanDayExercise item) async {
    var sets = item.prescribedSets;
    var minR = item.repRangeMin;
    var maxR = item.repRangeMax;
    var drop = item.dropSetEligible;
    final restCtrl = TextEditingController(text: item.restReference);

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(item.exercise.name),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Target Sets'),
                    Row(
                      children: [
                        IconButton(
                          onPressed: sets > 1 ? () => setS(() => sets--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$sets'),
                        IconButton(
                          onPressed: () => setS(() => sets++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Min Reps'),
                    Row(
                      children: [
                        IconButton(
                          onPressed: minR > 1 ? () => setS(() => minR--) : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$minR'),
                        IconButton(
                          onPressed: () => setS(() {
                            minR++;
                            if (maxR < minR) maxR = minR;
                          }),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Max Reps'),
                    Row(
                      children: [
                        IconButton(
                          onPressed: maxR > minR
                              ? () => setS(() => maxR--)
                              : null,
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$maxR'),
                        IconButton(
                          onPressed: () => setS(() => maxR++),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                TextField(
                  controller: restCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Rest Reference',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable Drop Sets'),
                  value: drop,
                  onChanged: (v) => setS(() => drop = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    await ref
        .read(planRepositoryProvider)
        .updateDayExerciseTargets(
          planDayExerciseId: item.id,
          dayId: widget.day.id,
          prescribedSets: sets,
          repRangeMin: minR,
          repRangeMax: maxR,
          restReference: restCtrl.text.trim(),
          dropSetEligible: drop,
        );
    _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final plans = ref.watch(allPlansProvider).valueOrNull ?? const [];
    final livePlan = plans.where((p) => p.id == widget.planId).firstOrNull;
    final liveDay =
        livePlan?.days.where((d) => d.id == widget.day.id).firstOrNull ??
        widget.day;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Edit ${liveDay.name}'),
        actions: [
          TextButton(
            onPressed: _saveDayHeader,
            child: const Text(
              'Save Day',
              style: TextStyle(
                color: AppColors.primaryOrange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _isRest
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.primaryOrange,
              foregroundColor: Colors.white,
              onPressed: _addExerciseSheet,
              icon: const Icon(Icons.add),
              label: const Text('Add Exercise'),
            ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Rest / Recovery Day'),
                    value: _isRest,
                    onChanged: (v) => setState(() => _isRest = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(labelText: 'Day Name'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _subtitleCtrl,
                    decoration: const InputDecoration(labelText: 'Subtitle'),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _musclesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Target Muscle Groups',
                    ),
                  ),
                  if (!_isRest) ...[
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: _category == 'rest' ? 'push' : _category,
                      decoration: const InputDecoration(labelText: 'Category'),
                      dropdownColor: AppColors.cardBackground,
                      items: const [
                        DropdownMenuItem(value: 'push', child: Text('Push')),
                        DropdownMenuItem(value: 'pull', child: Text('Pull')),
                        DropdownMenuItem(value: 'legs', child: Text('Legs')),
                        DropdownMenuItem(value: 'upper', child: Text('Upper')),
                        DropdownMenuItem(value: 'lower', child: Text('Lower')),
                        DropdownMenuItem(
                          value: 'full_body',
                          child: Text('Full Body'),
                        ),
                        DropdownMenuItem(
                          value: 'custom',
                          child: Text('Custom'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _category = v);
                      },
                    ),
                  ],
                ],
              ),
            ),
            if (!_isRest) ...[
              const SizedBox(height: 16),
              const Text(
                'Exercises (Drag handle to reorder)',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: liveDay.exercises.length,
                onReorder: (oldIndex, newIndex) async {
                  final list = List<PlanDayExercise>.from(liveDay.exercises);
                  if (newIndex > oldIndex) newIndex--;
                  final moved = list.removeAt(oldIndex);
                  list.insert(newIndex, moved);
                  await ref
                      .read(planRepositoryProvider)
                      .reorderDayExercises(
                        dayId: liveDay.id,
                        orderedPlanDayExerciseIds: list
                            .map((e) => e.id)
                            .toList(),
                      );
                  _refresh();
                },
                itemBuilder: (context, index) {
                  final item = liveDay.exercises[index];
                  return Container(
                    key: ValueKey('pde_${item.id}'),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: ListTile(
                      leading: ExerciseThumbnail(
                        assetPath: item.exercise.assetPath,
                        customPath: item.exercise.customThumbnailPath,
                        size: 42,
                      ),
                      title: Text(
                        item.exercise.name,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        '${item.prescribedSets} sets × ${item.repRangeMin}–${item.repRangeMax} · ${item.restReference}${item.dropSetEligible ? ' · Drop Set' : ''}',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.tune,
                              size: 18,
                              color: AppColors.primaryOrange,
                            ),
                            onPressed: () => _editTargetsDialog(item),
                          ),
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              size: 18,
                              color: AppColors.push,
                            ),
                            onPressed: () async {
                              await ref
                                  .read(planRepositoryProvider)
                                  .removeExerciseFromDay(
                                    planDayExerciseId: item.id,
                                    dayId: liveDay.id,
                                  );
                              _refresh();
                            },
                          ),
                          ReorderableDragStartListener(
                            index: index,
                            child: const Icon(
                              Icons.drag_handle,
                              color: AppColors.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
