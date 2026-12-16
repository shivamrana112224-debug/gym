import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/nutrition_models.dart';
import 'diet_plans_screen.dart';
import 'food_library_screen.dart';
import 'nutrition_goals_screen.dart';

class NutritionScreen extends ConsumerWidget {
  const NutritionScreen({super.key});

  void _shiftDate(WidgetRef ref, String currentStr, int deltaDays) {
    final dt = DateTime.tryParse(currentStr) ?? DateTime.now();
    final next = dt.add(Duration(days: deltaDays));
    ref.read(nutritionSelectedDateProvider.notifier).state = DateFormat(
      'yyyy-MM-dd',
    ).format(next);
  }

  Future<void> _showWaterSheet(
    BuildContext context,
    WidgetRef ref,
    String dateStr,
    DailyNutritionSummary summary,
  ) async {
    final customCtrl = TextEditingController(text: '300');
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  const Icon(
                    Icons.water_drop_rounded,
                    color: AppColors.water,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Water Intake',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              Text(
                '${summary.totalWaterMl} / ${summary.goal.waterMlTarget} ml today',
                style: const TextStyle(
                  color: AppColors.water,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  for (final ml in [100, 250, 500])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.water,
                            side: BorderSide(
                              color: AppColors.water.withValues(alpha: 0.45),
                            ),
                          ),
                          onPressed: () async {
                            await ref
                                .read(nutritionRepositoryProvider)
                                .addWater(dateStr, ml);
                            ref
                                .read(nutritionDataVersionProvider.notifier)
                                .state++;
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: Text('+$ml ml'),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: customCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Custom (ml)',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final ml = int.tryParse(customCtrl.text.trim()) ?? 0;
                        if (ml <= 0) return;
                        await ref
                            .read(nutritionRepositoryProvider)
                            .addWater(dateStr, ml);
                        ref.read(nutritionDataVersionProvider.notifier).state++;
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Add'),
                    ),
                  ),
                ],
              ),
              if (summary.waterLogs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: summary.waterLogs.take(6).map((w) {
                    return InputChip(
                      label: Text('${w.amountMl} ml'),
                      onDeleted: () async {
                        await ref
                            .read(nutritionRepositoryProvider)
                            .deleteWaterLog(w.id!);
                        ref.read(nutritionDataVersionProvider.notifier).state++;
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showSupplementSheet(
    BuildContext context,
    WidgetRef ref,
    String dateStr,
    List<Supplement> supplements,
    List<SupplementLog> logs,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  const Icon(
                    Icons.medication_rounded,
                    color: AppColors.dropSet,
                    size: 22,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add Supplement',
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Choose a supplement to add',
                          style: TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.35,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: supplements.take(4).map((s) {
                  final logged = logs.any((l) => l.supplementName == s.name);
                  return InkWell(
                    onTap: () async {
                      await ref
                          .read(nutritionRepositoryProvider)
                          .logSupplement(
                            supplementId: s.id,
                            name: s.name,
                            quantity: s.defaultQty,
                            unit: s.defaultUnit,
                            date: dateStr,
                          );
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cardBackground,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: logged ? AppColors.success : AppColors.border,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: AppColors.dropSet.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(
                              logged
                                  ? Icons.check_circle
                                  : Icons.medication_outlined,
                              color: logged
                                  ? AppColors.success
                                  : AppColors.dropSet,
                              size: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  s.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.primaryText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${s.defaultQty.toStringAsFixed(0)} ${s.defaultUnit}',
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right,
                            size: 16,
                            color: AppColors.secondaryText,
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
              if (logs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: logs.map((l) {
                    return InputChip(
                      label: Text(
                        '${l.supplementName} (${l.quantity} ${l.unit})',
                      ),
                      onDeleted: () async {
                        await ref
                            .read(nutritionRepositoryProvider)
                            .deleteSupplementLog(l.id!);
                        ref.read(nutritionDataVersionProvider.notifier).state++;
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _addCustomSupplement(context, ref, dateStr);
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add Custom Supplement'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _addCustomSupplement(
    BuildContext context,
    WidgetRef ref,
    String date,
  ) async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final unitCtrl = TextEditingController(text: 'serving');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Log Supplement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Supplement Name',
                hintText: 'e.g. Creatine Monohydrate',
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: qtyCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Qty'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: unitCtrl,
                    decoration: const InputDecoration(labelText: 'Unit'),
                  ),
                ),
              ],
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
            child: const Text('Log'),
          ),
        ],
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    await ref
        .read(nutritionRepositoryProvider)
        .logSupplement(
          name: nameCtrl.text.trim(),
          quantity: double.tryParse(qtyCtrl.text.trim()) ?? 1,
          unit: unitCtrl.text.trim().isEmpty ? 'serving' : unitCtrl.text.trim(),
          date: date,
        );
    ref.read(nutritionDataVersionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dateStr = ref.watch(nutritionSelectedDateProvider);
    final summaryAsync = ref.watch(dailyNutritionSummaryProvider);
    final supplements = ref.watch(supplementsProvider).valueOrNull ?? const [];

    final parsed = DateTime.tryParse(dateStr) ?? DateTime.now();
    final isToday = dateStr == DateFormat('yyyy-MM-dd').format(DateTime.now());
    final dateLabel = isToday
        ? 'Today, ${DateFormat('MMM d').format(parsed)}'
        : DateFormat('EEE, MMM d, yyyy').format(parsed);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.primaryOrange,
                              AppColors.primaryOrange.withValues(alpha: 0.72),
                            ],
                          ),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: const Icon(
                          Icons.restaurant_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nutrition',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const Text(
                              'Track food, calories, water & supplements',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _headerIconBox(
                        tooltip: 'Diet Plans & Saved Meals',
                        icon: Icons.bookmark_border_rounded,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DietPlansAndMealsScreen(logDate: dateStr),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (summaryAsync.valueOrNull != null)
                        _headerIconBox(
                          tooltip: 'Nutrition Goals',
                          icon: Icons.settings_outlined,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => NutritionGoalsScreen(
                                currentGoal: summaryAsync.valueOrNull!.goal,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border, width: 0.85),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => _shiftDate(ref, dateStr, -1),
                          visualDensity: VisualDensity.compact,
                        ),
                        InkWell(
                          onTap: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: parsed,
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 30),
                              ),
                            );
                            if (picked != null) {
                              ref
                                  .read(nutritionSelectedDateProvider.notifier)
                                  .state = DateFormat(
                                'yyyy-MM-dd',
                              ).format(picked);
                            }
                          },
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 15,
                                color: AppColors.secondaryText,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                dateLabel,
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right),
                          onPressed: () => _shiftDate(ref, dateStr, 1),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: summaryAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (summary) {
                  return ListView(
                    key: const PageStorageKey('nutrition_scroll'),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    children: [
                      _CalorieAndMacroCard(summary: summary),
                      const SizedBox(height: 10),
                      _QuickActionsRow(
                        dateStr: dateStr,
                        onCopyYesterday: () async {
                          final count = await ref
                              .read(nutritionRepositoryProvider)
                              .copyYesterdayDiet(dateStr);
                          ref
                              .read(nutritionDataVersionProvider.notifier)
                              .state++;
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  count > 0
                                      ? 'Copied $count food items from yesterday.'
                                      : 'No food logs found for yesterday.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _WaterCompactCard(
                              summary: summary,
                              onTap: () => _showWaterSheet(
                                context,
                                ref,
                                dateStr,
                                summary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SupplementsCompactCard(
                              logs: summary.supplementLogs,
                              onTap: () => _showSupplementSheet(
                                context,
                                ref,
                                dateStr,
                                supplements,
                                summary.supplementLogs,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          const Icon(
                            Icons.restaurant_rounded,
                            color: AppColors.primaryOrange,
                            size: 18,
                          ),
                          const SizedBox(width: 7),
                          const Expanded(
                            child: Text(
                              "Today's Meals",
                              style: TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              if (summary.mealCategories.isNotEmpty) {
                                _openQuickAddSheet(
                                  context,
                                  dateStr,
                                  summary.mealCategories.first,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primaryOrange,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.add,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                  SizedBox(width: 3),
                                  Text(
                                    'Add Food',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: summary.mealCategories.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                              childAspectRatio: 0.92,
                            ),
                        itemBuilder: (context, idx) {
                          final cat = summary.mealCategories[idx];
                          final catLogs = summary.logs
                              .where((l) => l.mealCategoryName == cat.name)
                              .toList();
                          return _MealGridTile(
                            category: cat,
                            logs: catLogs,
                            onAddTap: () =>
                                _openQuickAddSheet(context, dateStr, cat),
                            onCardTap: () {
                              if (catLogs.isEmpty) {
                                _openQuickAddSheet(context, dateStr, cat);
                              } else {
                                _showMealItemsSheet(
                                  context,
                                  ref,
                                  dateStr,
                                  cat,
                                  catLogs,
                                );
                              }
                            },
                          );
                        },
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openQuickAddSheet(
    BuildContext context,
    String dateStr,
    MealCategory cat,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QuickAddFoodSheet(logDate: dateStr, mealCategory: cat),
    );
  }

  Future<void> _showMealItemsSheet(
    BuildContext context,
    WidgetRef ref,
    String dateStr,
    MealCategory cat,
    List<FoodLog> logs,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.secondaryBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
                      cat.name,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const Divider(color: AppColors.border),
              ...logs.map(
                (l) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    '${l.foodName} (${l.quantity} ${l.unit})',
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    '${l.calories.round()} kcal · P ${l.protein.toStringAsFixed(1)}g · C ${l.carbs.toStringAsFixed(1)}g · F ${l.fats.toStringAsFixed(1)}g',
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(
                      Icons.delete_outline,
                      color: AppColors.push,
                      size: 18,
                    ),
                    onPressed: () async {
                      await ref
                          .read(nutritionRepositoryProvider)
                          .deleteFoodLog(l.id!);
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    _openQuickAddSheet(context, dateStr, cat);
                  },
                  icon: const Icon(Icons.add),
                  label: Text('Add to ${cat.name}'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerIconBox({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.inputBackground,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: AppColors.primaryOrange.withValues(alpha: 0.45),
              width: 0.9,
            ),
          ),
          child: Icon(icon, size: 19, color: AppColors.primaryOrange),
        ),
      ),
    );
  }
}

class _CalorieAndMacroCard extends StatelessWidget {
  const _CalorieAndMacroCard({required this.summary});

  final DailyNutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final target = summary.goal.caloriesTarget.clamp(1, 10000);
    final consumed = summary.totalCalories;
    final progress = (consumed / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF231407), Color(0xFF141414)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.38),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 500),
            builder: (_, val, __) => SizedBox(
              width: 102,
              height: 102,
              child: CustomPaint(
                painter: _CalorieRingPainter(
                  progress: val,
                  color: consumed > target
                      ? AppColors.push
                      : AppColors.primaryOrange,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        color: AppColors.primaryOrange,
                        size: 16,
                      ),
                      Text(
                        '${consumed.round()}',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          height: 1.1,
                        ),
                      ),
                      Text(
                        '/ ${NumberFormat('#,###').format(target.round())}\nkcal',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 9.5,
                          height: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _macroTile(
                    icon: Icons.fitness_center_rounded,
                    label: 'Protein',
                    val: summary.totalProtein,
                    target: summary.goal.proteinTarget,
                    color: AppColors.protein,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _macroTile(
                    icon: Icons.grain_rounded,
                    label: 'Carbs',
                    val: summary.totalCarbs,
                    target: summary.goal.carbsTarget,
                    color: AppColors.carbs,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _macroTile(
                    icon: Icons.water_drop_outlined,
                    label: 'Fats',
                    val: summary.totalFats,
                    target: summary.goal.fatsTarget,
                    color: AppColors.fats,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroTile({
    required IconData icon,
    required String label,
    required double val,
    required double target,
    required Color color,
  }) {
    final pct = target > 0 ? (val / target).clamp(0.0, 1.0) : 0.0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.16), const Color(0xFF141414)],
        ),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 0.85),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 17),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: val.toStringAsFixed(0),
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${target.round()} g',
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 7),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 3.5,
              backgroundColor: AppColors.secondaryBackground,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalorieRingPainter extends CustomPainter {
  _CalorieRingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = min(size.width, size.height) / 2 - 6;
    const stroke = 8.0;
    final bgPaint = Paint()
      ..color = const Color(0xFF2B2B2B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      2 * pi * progress,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CalorieRingPainter old) =>
      old.progress != progress || old.color != color;
}

class _QuickActionsRow extends StatelessWidget {
  const _QuickActionsRow({
    required this.dateStr,
    required this.onCopyYesterday,
  });

  final String dateStr;
  final VoidCallback onCopyYesterday;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _pillBtn(
            icon: Icons.history,
            label: 'Copy Yesterday',
            onTap: onCopyYesterday,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _pillBtn(
            icon: Icons.bookmark_border_rounded,
            label: 'Saved Meals',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    DietPlansAndMealsScreen(logDate: dateStr, initialTab: 1),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pillBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        height: 42,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              AppColors.primaryOrange.withValues(alpha: 0.14),
              const Color(0xFF141414),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: AppColors.primaryOrange.withValues(alpha: 0.50),
            width: 0.9,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: AppColors.primaryOrange),
                const SizedBox(width: 7),
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.primaryOrange,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WaterCompactCard extends StatelessWidget {
  const _WaterCompactCard({required this.summary, required this.onTap});

  final DailyNutritionSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final target = summary.goal.waterMlTarget;
    final current = summary.totalWaterMl;
    final pct = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.water.withValues(alpha: 0.18),
              const Color(0xFF141414),
            ],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: AppColors.water.withValues(alpha: 0.45),
            width: 0.9,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.water_drop_rounded,
                  color: AppColors.water,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Water',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${NumberFormat('#,###').format(current)} / ${NumberFormat('#,###').format(target)} ml',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.water,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.water.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.water.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.add,
                    color: AppColors.primaryText,
                    size: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: pct,
                minHeight: 3.5,
                backgroundColor: AppColors.secondaryBackground,
                valueColor: const AlwaysStoppedAnimation(AppColors.water),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupplementsCompactCard extends StatelessWidget {
  const _SupplementsCompactCard({required this.logs, required this.onTap});

  final List<SupplementLog> logs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppColors.dropSet.withValues(alpha: 0.18),
              const Color(0xFF141414),
            ],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: AppColors.dropSet.withValues(alpha: 0.45),
            width: 0.9,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                const Icon(
                  Icons.medication_rounded,
                  color: AppColors.dropSet,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Supplements',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        logs.isEmpty
                            ? 'Tap to log'
                            : '${logs.length} logged today',
                        style: const TextStyle(
                          color: AppColors.dropSet,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.dropSet.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppColors.dropSet.withValues(alpha: 0.45),
                    ),
                  ),
                  child: const Icon(
                    Icons.add,
                    color: AppColors.primaryText,
                    size: 16,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: logs.isNotEmpty ? 1.0 : 0.0,
                minHeight: 3.5,
                backgroundColor: AppColors.secondaryBackground,
                valueColor: const AlwaysStoppedAnimation(AppColors.dropSet),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAddFoodSheet extends ConsumerStatefulWidget {
  const _QuickAddFoodSheet({required this.logDate, required this.mealCategory});

  final String logDate;
  final MealCategory mealCategory;

  @override
  ConsumerState<_QuickAddFoodSheet> createState() => _QuickAddFoodSheetState();
}

class _QuickAddFoodSheetState extends ConsumerState<_QuickAddFoodSheet> {
  String _query = '';
  List<FoodItem> _foods = const [];
  FoodItem? _selected;
  double _qty = 100;

  static const _quickKeywords = [
    ('Oats', 'Oats'),
    ('Banana', 'Banana'),
    ('Milk', 'Milk'),
    ('Egg', 'Egg'),
    ('Paneer', 'Paneer'),
    ('Nuts', 'Peanuts'),
  ];

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String q) async {
    final list = await ref
        .read(nutritionRepositoryProvider)
        .searchFoods(query: q);
    if (mounted) {
      setState(() {
        _foods = list.take(12).toList();
        _selected ??= _foods.isNotEmpty ? _foods.first : null;
        if (_selected != null) _qty = _selected!.referenceQty;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final f = _selected;
    final mult = f != null ? (f.multiplierFor(_qty, f.referenceUnit) ?? 1) : 1;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.restaurant_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Add Food – ${widget.mealCategory.name}',
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: AppColors.secondaryText),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    icon: const Icon(Icons.search, size: 16),
                    label: const Text(
                      'Search Food',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FoodLibraryScreen(
                            logDate: widget.logDate,
                            mealCategoryName: widget.mealCategory.name,
                            mealCategoryId: widget.mealCategory.id,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.menu_book_outlined, size: 16),
                    label: const Text(
                      'Full Library',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              decoration: const InputDecoration(
                hintText: 'Search food (e.g. oats, banana, milk)',
                prefixIcon: Icon(Icons.search, color: AppColors.secondaryText),
              ),
              onChanged: (v) {
                _query = v;
                _search(v);
              },
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ..._quickKeywords.map((kw) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ActionChip(
                        label: Text(
                          kw.$1,
                          style: const TextStyle(fontSize: 11),
                        ),
                        onPressed: () async {
                          final list = await ref
                              .read(nutritionRepositoryProvider)
                              .searchFoods(query: kw.$2);
                          if (list.isNotEmpty && mounted) {
                            setState(() {
                              _selected = list.first;
                              _qty = list.first.referenceQty;
                            });
                          }
                        },
                      ),
                    );
                  }),
                ],
              ),
            ),
            if (_query.isNotEmpty && _foods.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 110),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: _foods.length,
                  itemBuilder: (_, i) {
                    final item = _foods[i];
                    return ListTile(
                      dense: true,
                      title: Text(item.name),
                      subtitle: Text(
                        '${item.calories.round()} kcal / ${item.referenceQty.toStringAsFixed(0)} ${item.referenceUnit}',
                        style: const TextStyle(fontSize: 11),
                      ),
                      onTap: () => setState(() {
                        _selected = item;
                        _qty = item.referenceQty;
                      }),
                    );
                  },
                ),
              ),
            if (f != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            f.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '${f.calories.round()} kcal per ${f.referenceQty.toStringAsFixed(0)} ${f.referenceUnit}',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final step =
                            f.referenceUnit == 'g' || f.referenceUnit == 'ml'
                            ? 25.0
                            : 1.0;
                        setState(() => _qty = max(step, _qty - step));
                      },
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    Text(
                      '${_qty.toStringAsFixed(0)} ${f.referenceUnit}',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    IconButton(
                      onPressed: () {
                        final step =
                            f.referenceUnit == 'g' || f.referenceUnit == 'ml'
                            ? 25.0
                            : 1.0;
                        setState(() => _qty += step);
                      },
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _macroMini(
                    '${(f.calories * mult).round()}',
                    'kcal',
                    AppColors.primaryOrange,
                  ),
                  _macroMini(
                    '${(f.protein * mult).toStringAsFixed(1)} g',
                    'Protein',
                    AppColors.protein,
                  ),
                  _macroMini(
                    '${(f.carbs * mult).toStringAsFixed(1)} g',
                    'Carbs',
                    AppColors.carbs,
                  ),
                  _macroMini(
                    '${(f.fats * mult).toStringAsFixed(1)} g',
                    'Fats',
                    AppColors.fats,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    await ref
                        .read(nutritionRepositoryProvider)
                        .logFoodFromItem(
                          date: widget.logDate,
                          mealCategoryName: widget.mealCategory.name,
                          mealCategoryId: widget.mealCategory.id,
                          food: f,
                          quantity: _qty,
                          unit: f.referenceUnit,
                        );
                    ref.read(nutritionDataVersionProvider.notifier).state++;
                    if (context.mounted) Navigator.pop(context);
                  },
                  icon: const Icon(Icons.add),
                  label: Text('Add to ${widget.mealCategory.name}'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _macroMini(String val, String label, Color color) {
    return Column(
      children: [
        Text(
          val,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 10),
        ),
      ],
    );
  }
}

class _MealGridTile extends StatelessWidget {
  const _MealGridTile({
    required this.category,
    required this.logs,
    required this.onAddTap,
    required this.onCardTap,
  });

  final MealCategory category;
  final List<FoodLog> logs;
  final VoidCallback onAddTap;
  final VoidCallback onCardTap;

  (IconData, Color, String) _visualForMeal(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('breakfast')) {
      return (
        Icons.free_breakfast_rounded,
        AppColors.primaryOrange,
        'Breakfast',
      );
    }
    if (lower.contains('mid-morning')) {
      return (Icons.bakery_dining_rounded, AppColors.carbs, 'Mid-Morning');
    }
    if (lower.contains('lunch')) {
      return (Icons.lunch_dining_rounded, AppColors.success, 'Lunch');
    }
    if (lower.contains('evening')) {
      return (Icons.cookie_outlined, AppColors.primaryOrange, 'Evening Snack');
    }
    if (lower.contains('pre-workout')) {
      return (Icons.bolt_rounded, AppColors.carbs, 'Pre-Workout');
    }
    if (lower.contains('post-workout')) {
      return (Icons.local_drink_rounded, AppColors.dropSet, 'Post-Workout');
    }
    if (lower.contains('dinner')) {
      return (Icons.dinner_dining_rounded, AppColors.water, 'Dinner');
    }
    return (Icons.restaurant_rounded, AppColors.primaryOrange, name);
  }

  @override
  Widget build(BuildContext context) {
    final vis = _visualForMeal(category.name);
    final totalCal = logs.fold<double>(0, (s, l) => s + l.calories);
    final hasLogs = logs.isNotEmpty;

    return InkWell(
      onTap: onCardTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              (hasLogs ? AppColors.success : AppColors.primaryOrange)
                  .withValues(alpha: 0.14),
              const Color(0xFF141414),
            ],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: (hasLogs ? AppColors.success : AppColors.primaryOrange)
                .withValues(alpha: 0.35),
            width: 0.9,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: vis.$2.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(vis.$1, color: vis.$2, size: 19),
            ),
            Text(
              vis.$3,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (hasLogs)
              Text(
                '${totalCal.round()} kcal',
                style: const TextStyle(
                  color: AppColors.success,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              )
            else
              InkWell(
                onTap: onAddTap,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 46,
                  height: 22,
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primaryOrange.withValues(alpha: 0.45),
                      width: 0.75,
                    ),
                  ),
                  child: const Icon(
                    Icons.add,
                    color: AppColors.primaryText,
                    size: 14,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
