import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/workout_plan_models.dart';
import 'edit_workout_day_screen.dart';

class ManagePlansScreen extends ConsumerWidget {
  const ManagePlansScreen({super.key});

  void _refresh(WidgetRef ref) {
    ref.read(planDataVersionProvider.notifier).state++;
    ref.read(workoutDataVersionProvider.notifier).state++;
  }

  Future<void> _createPlanDialog(BuildContext context, WidgetRef ref) async {
    final nameCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Create Workout Plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Plan Name',
                hintText: 'e.g. 4-Day Upper / Lower',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    await ref
        .read(planRepositoryProvider)
        .createPlan(
          name: nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
          activateImmediately: true,
        );
    _refresh(ref);
  }

  Future<void> _renamePlanDialog(
    BuildContext context,
    WidgetRef ref,
    WorkoutPlan plan,
  ) async {
    final nameCtrl = TextEditingController(text: plan.name);
    final descCtrl = TextEditingController(text: plan.description);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Rename Plan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Plan Name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descCtrl,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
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
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    await ref
        .read(planRepositoryProvider)
        .renamePlan(
          plan.id,
          nameCtrl.text.trim(),
          description: descCtrl.text.trim(),
        );
    _refresh(ref);
  }

  Future<void> _restoreDefault(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Restore Default PPL Plan?'),
        content: const Text(
          'This restores the original 6-day PPL routine (30 exercises, 80 working sets, 6 drop-set exercises) and activates it. Your workout history, custom exercises, nutrition logs, and physique photos will NOT be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore Default'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    await ref.read(planRepositoryProvider).restoreDefaultPplPlan();
    _refresh(ref);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Default 6-Day PPL Plan restored and activated.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plansAsync = ref.watch(allPlansProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Manage Workout Plans'),
        actions: [
          TextButton.icon(
            onPressed: () => _restoreDefault(context, ref),
            icon: const Icon(
              Icons.restore,
              color: AppColors.primaryOrange,
              size: 18,
            ),
            label: const Text(
              'Restore PPL',
              style: TextStyle(color: AppColors.primaryOrange, fontSize: 12),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        onPressed: () => _createPlanDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('New Plan'),
      ),
      body: SafeArea(
        child: plansAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Error: $e')),
          data: (plans) {
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              itemCount: plans.length,
              itemBuilder: (context, index) {
                final plan = plans[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: plan.isActive
                          ? AppColors.primaryOrange
                          : AppColors.border,
                      width: plan.isActive ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              plan.name,
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (plan.isActive)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.success.withValues(
                                  alpha: 0.18,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Active',
                                style: TextStyle(
                                  color: AppColors.success,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          else if (plan.isDefaultBuiltin)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.secondaryText.withValues(
                                  alpha: 0.18,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                'Built-in Reference',
                                style: TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${plan.totalWorkoutDays} workout days · ${plan.totalExercises} exercises · ${plan.totalSets} sets',
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (!plan.isActive && !plan.isDefaultBuiltin)
                            OutlinedButton(
                              onPressed: () async {
                                await ref
                                    .read(planRepositoryProvider)
                                    .activatePlan(plan.id);
                                _refresh(ref);
                              },
                              child: const Text('Activate'),
                            ),
                          if (!plan.isDefaultBuiltin)
                            OutlinedButton(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      EditPlanDaysScreen(planId: plan.id),
                                ),
                              ),
                              child: const Text('Customize Days'),
                            ),
                          OutlinedButton(
                            onPressed: () async {
                              await ref
                                  .read(planRepositoryProvider)
                                  .duplicatePlan(plan.id);
                              _refresh(ref);
                            },
                            child: const Text('Duplicate'),
                          ),
                          if (!plan.isDefaultBuiltin)
                            IconButton(
                              icon: const Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: AppColors.secondaryText,
                              ),
                              onPressed: () =>
                                  _renamePlanDialog(context, ref, plan),
                            ),
                          if (!plan.isDefaultBuiltin && !plan.isActive)
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 18,
                                color: AppColors.push,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(planRepositoryProvider)
                                    .deletePlan(plan.id);
                                _refresh(ref);
                              },
                            ),
                        ],
                      ),
                    ],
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
