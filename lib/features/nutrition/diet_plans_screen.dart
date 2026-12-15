import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/nutrition_models.dart';
import 'food_library_screen.dart';

class DietPlansAndMealsScreen extends ConsumerStatefulWidget {
  const DietPlansAndMealsScreen({
    super.key,
    required this.logDate,
    this.initialTab = 0,
  });

  final String logDate;
  final int initialTab;

  @override
  ConsumerState<DietPlansAndMealsScreen> createState() =>
      _DietPlansAndMealsScreenState();
}

class _DietPlansAndMealsScreenState
    extends ConsumerState<DietPlansAndMealsScreen> {
  late int _tab;

  @override
  void initState() {
    super.initState();
    _tab = widget.initialTab;
  }

  Future<void> _createDietPlan() async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('New Diet Plan'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Plan Name',
            hintText: 'e.g. Lean Bulk 2600 kcal',
          ),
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
    if (ok != true || ctrl.text.trim().isEmpty) return;
    await ref
        .read(nutritionRepositoryProvider)
        .createDietPlan(name: ctrl.text.trim());
    ref.read(nutritionDataVersionProvider.notifier).state++;
  }

  Future<void> _createSavedMeal() async {
    final nameCtrl = TextEditingController();
    final items = <({FoodItem food, double quantity, String unit})>[];

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: const Text('Create Saved Meal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Meal Name',
                    hintText: 'e.g. Oats + Milk + Soya',
                  ),
                ),
                const SizedBox(height: 10),
                ...items.map(
                  (it) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(it.food.name),
                    subtitle: Text('${it.quantity} ${it.unit}'),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked =
                        await Navigator.push<
                          ({FoodItem food, double quantity, String unit})
                        >(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FoodLibraryScreen(
                              logDate: widget.logDate,
                              mealCategoryName: 'Saved Meal',
                              selectionOnly: true,
                            ),
                          ),
                        );
                    if (picked != null) {
                      setS(() => items.add(picked));
                    }
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Ingredient'),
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
              child: const Text('Save Meal'),
            ),
          ],
        ),
      ),
    );

    if (ok != true || nameCtrl.text.trim().isEmpty || items.isEmpty) return;
    await ref
        .read(nutritionRepositoryProvider)
        .createSavedMeal(
          name: nameCtrl.text.trim(),
          items: items
              .map(
                (i) => (foodId: i.food.id!, quantity: i.quantity, unit: i.unit),
              )
              .toList(),
        );
    ref.read(nutritionDataVersionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(dietPlansProvider);
    final mealsAsync = ref.watch(savedMealsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Diet Plans & Saved Meals')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        onPressed: _tab == 0 ? _createDietPlan : _createSavedMeal,
        icon: const Icon(Icons.add),
        label: Text(_tab == 0 ? 'New Diet Plan' : 'New Saved Meal'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Diet Plans')),
                      selected: _tab == 0,
                      selectedColor: AppColors.primaryOrange,
                      onSelected: (_) => setState(() => _tab = 0),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(child: Text('Saved Meals')),
                      selected: _tab == 1,
                      selectedColor: AppColors.primaryOrange,
                      onSelected: (_) => setState(() => _tab = 1),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _tab == 0
                  ? plansAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(child: Text('Error: $e')),
                      data: (plans) => _buildDietPlansList(plans),
                    )
                  : mealsAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (e, _) => Center(child: Text('Error: $e')),
                      data: (meals) => _buildSavedMealsList(meals),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDietPlansList(List<DietPlan> plans) {
    if (plans.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No diet plans yet. Create separate Workout Day and Rest Day templates. Planned meals never auto-log until you tap Log.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: plans.length,
      itemBuilder: (_, i) {
        final p = plans[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: p.isActive ? AppColors.primaryOrange : AppColors.border,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      p.name,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (p.isActive)
                    const Text(
                      'Active',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    )
                  else
                    TextButton(
                      onPressed: () async {
                        await ref
                            .read(nutritionRepositoryProvider)
                            .activateDietPlan(p.id);
                        ref.read(nutritionDataVersionProvider.notifier).state++;
                      },
                      child: const Text('Activate'),
                    ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: AppColors.push,
                    ),
                    onPressed: () async {
                      await ref
                          .read(nutritionRepositoryProvider)
                          .deleteDietPlan(p.id);
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                    },
                  ),
                ],
              ),
              ...p.days.map((day) {
                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${day.label} (${day.plannedCalories.round()} kcal)',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(
                                onPressed: () async {
                                  final picked =
                                      await Navigator.push<
                                        ({
                                          FoodItem food,
                                          double quantity,
                                          String unit,
                                        })
                                      >(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => FoodLibraryScreen(
                                            logDate: widget.logDate,
                                            mealCategoryName: day.label,
                                            selectionOnly: true,
                                          ),
                                        ),
                                      );
                                  if (picked != null) {
                                    await ref
                                        .read(nutritionRepositoryProvider)
                                        .addFoodToDietPlanDay(
                                          dietPlanDayId: day.id,
                                          mealCategoryName: 'Lunch',
                                          foodId: picked.food.id!,
                                          quantity: picked.quantity,
                                          unit: picked.unit,
                                        );
                                    ref
                                        .read(
                                          nutritionDataVersionProvider.notifier,
                                        )
                                        .state++;
                                  }
                                },
                                child: const Text('+ Food'),
                              ),
                              if (day.foods.isNotEmpty)
                                TextButton(
                                  onPressed: () async {
                                    await ref
                                        .read(nutritionRepositoryProvider)
                                        .logPlannedDayToDate(
                                          day,
                                          widget.logDate,
                                        );
                                    ref
                                        .read(
                                          nutritionDataVersionProvider.notifier,
                                        )
                                        .state++;
                                    if (mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Logged ${day.label} to ${widget.logDate}.',
                                          ),
                                        ),
                                      );
                                    }
                                  },
                                  child: const Text('Log All'),
                                ),
                            ],
                          ),
                        ],
                      ),
                      ...day.foods.map(
                        (f) => Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${f.food.name} (${f.quantity} ${f.unit})',
                                style: const TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.close,
                                size: 15,
                                color: AppColors.secondaryText,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(nutritionRepositoryProvider)
                                    .removeFoodFromDietPlan(f.id);
                                ref
                                    .read(nutritionDataVersionProvider.notifier)
                                    .state++;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSavedMealsList(List<SavedMeal> meals) {
    if (meals.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'No saved meals yet. Save combinations like "100g Oats + 200ml Milk + 52g Soya Chunks" for 1-tap logging.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.secondaryText),
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      itemCount: meals.length,
      itemBuilder: (_, i) {
        final m = meals[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      m.name,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      await ref
                          .read(nutritionRepositoryProvider)
                          .logSavedMeal(
                            meal: m,
                            date: widget.logDate,
                            mealCategoryName: 'Post-Workout',
                          );
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Logged "${m.name}".')),
                        );
                      }
                    },
                    child: const Text('Log Meal'),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      size: 18,
                      color: AppColors.push,
                    ),
                    onPressed: () async {
                      await ref
                          .read(nutritionRepositoryProvider)
                          .deleteSavedMeal(m.id);
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                    },
                  ),
                ],
              ),
              Text(
                '${m.totalCalories.round()} kcal · P ${m.totalProtein.toStringAsFixed(1)}g · C ${m.totalCarbs.toStringAsFixed(1)}g · F ${m.totalFats.toStringAsFixed(1)}g',
                style: const TextStyle(
                  color: AppColors.primaryOrange,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              ...m.items.map(
                (it) => Text(
                  '• ${it.food.name}: ${it.quantity} ${it.unit}',
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
