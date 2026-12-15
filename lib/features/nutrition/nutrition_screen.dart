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

  Future<void> _addCustomWater(
    BuildContext context,
    WidgetRef ref,
    String date,
  ) async {
    final ctrl = TextEditingController(text: '300');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Add Water (ml)'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Amount (ml)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final ml = int.tryParse(ctrl.text.trim()) ?? 0;
    if (ml <= 0) return;
    await ref.read(nutritionRepositoryProvider).addWater(date, ml);
    ref.read(nutritionDataVersionProvider.notifier).state++;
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
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 8),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nutrition',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const Text(
                              'Offline calories, macros, water & supplements',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Diet Plans & Saved Meals',
                        icon: const Icon(
                          Icons.restaurant_menu,
                          color: AppColors.primaryOrange,
                        ),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                DietPlansAndMealsScreen(logDate: dateStr),
                          ),
                        ),
                      ),
                      if (summaryAsync.valueOrNull != null)
                        IconButton(
                          tooltip: 'Nutrition Goals',
                          icon: const Icon(
                            Icons.flag_outlined,
                            color: AppColors.primaryOrange,
                          ),
                          onPressed: () => Navigator.push(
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
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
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
                          child: Text(
                            dateLabel,
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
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
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 12),
                      _WaterTrackerCard(
                        summary: summary,
                        onAddWater: (ml) async {
                          await ref
                              .read(nutritionRepositoryProvider)
                              .addWater(dateStr, ml);
                          ref
                              .read(nutritionDataVersionProvider.notifier)
                              .state++;
                        },
                        onCustomWater: () =>
                            _addCustomWater(context, ref, dateStr),
                        onDeleteWater: (id) async {
                          await ref
                              .read(nutritionRepositoryProvider)
                              .deleteWaterLog(id);
                          ref
                              .read(nutritionDataVersionProvider.notifier)
                              .state++;
                        },
                      ),
                      const SizedBox(height: 12),
                      _SupplementsCard(
                        supplements: supplements,
                        logs: summary.supplementLogs,
                        onQuickLog: (s) async {
                          await ref
                              .read(nutritionRepositoryProvider)
                              .logSupplement(
                                supplementId: s.id,
                                name: s.name,
                                quantity: s.defaultQty,
                                unit: s.defaultUnit,
                                date: dateStr,
                              );
                          ref
                              .read(nutritionDataVersionProvider.notifier)
                              .state++;
                        },
                        onCustom: () =>
                            _addCustomSupplement(context, ref, dateStr),
                        onDeleteLog: (id) async {
                          await ref
                              .read(nutritionRepositoryProvider)
                              .deleteSupplementLog(id);
                          ref
                              .read(nutritionDataVersionProvider.notifier)
                              .state++;
                        },
                      ),
                      const SizedBox(height: 12),
                      ...summary.mealCategories.map((cat) {
                        final catLogs = summary.logs
                            .where((l) => l.mealCategoryName == cat.name)
                            .toList();
                        return _MealCategoryCard(
                          category: cat,
                          logs: catLogs,
                          onAddFood: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FoodLibraryScreen(
                                logDate: dateStr,
                                mealCategoryName: cat.name,
                                mealCategoryId: cat.id,
                              ),
                            ),
                          ),
                          onDeleteLog: (id) async {
                            await ref
                                .read(nutritionRepositoryProvider)
                                .deleteFoodLog(id);
                            ref
                                .read(nutritionDataVersionProvider.notifier)
                                .state++;
                          },
                        );
                      }),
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
}

class _CalorieAndMacroCard extends StatelessWidget {
  const _CalorieAndMacroCard({required this.summary});

  final DailyNutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final target = summary.goal.caloriesTarget.clamp(1, 10000);
    final consumed = summary.totalCalories;
    final remaining = (target - consumed).round();
    final progress = (consumed / target).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress),
                duration: const Duration(milliseconds: 500),
                builder: (_, val, __) => SizedBox(
                  width: 96,
                  height: 96,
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
                          Text(
                            '${consumed.round()}',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'kcal',
                            style: TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      remaining >= 0
                          ? '$remaining kcal remaining'
                          : '${remaining.abs()} kcal over target',
                      style: TextStyle(
                        color: remaining >= 0
                            ? AppColors.primaryText
                            : AppColors.push,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Target: ${target.round()} kcal · Fiber: ${summary.totalFiber.toStringAsFixed(1)}/${summary.goal.fiberTarget.round()} g',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    _macroBar(
                      'Protein',
                      summary.totalProtein,
                      summary.goal.proteinTarget,
                      AppColors.protein,
                    ),
                    const SizedBox(height: 6),
                    _macroBar(
                      'Carbs',
                      summary.totalCarbs,
                      summary.goal.carbsTarget,
                      AppColors.carbs,
                    ),
                    const SizedBox(height: 6),
                    _macroBar(
                      'Fats',
                      summary.totalFats,
                      summary.goal.fatsTarget,
                      AppColors.fats,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _macroBar(String label, double val, double target, Color color) {
    final pct = target > 0 ? (val / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.secondaryText,
                fontSize: 11,
              ),
            ),
            Text(
              '${val.toStringAsFixed(0)} / ${target.round()} g',
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: AppColors.secondaryBackground,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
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
      ..color = AppColors.secondaryBackground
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
          child: OutlinedButton.icon(
            onPressed: onCopyYesterday,
            icon: const Icon(Icons.history, size: 16),
            label: const Text('Copy Yesterday', style: TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    DietPlansAndMealsScreen(logDate: dateStr, initialTab: 1),
              ),
            ),
            icon: const Icon(Icons.bookmark_border, size: 16),
            label: const Text('Saved Meals', style: TextStyle(fontSize: 12)),
          ),
        ),
      ],
    );
  }
}

class _WaterTrackerCard extends StatelessWidget {
  const _WaterTrackerCard({
    required this.summary,
    required this.onAddWater,
    required this.onCustomWater,
    required this.onDeleteWater,
  });

  final DailyNutritionSummary summary;
  final ValueChanged<int> onAddWater;
  final VoidCallback onCustomWater;
  final ValueChanged<int> onDeleteWater;

  @override
  Widget build(BuildContext context) {
    final target = summary.goal.waterMlTarget;
    final current = summary.totalWaterMl;
    final pct = target > 0 ? (current / target).clamp(0.0, 1.0) : 0.0;

    return Container(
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
              const Icon(
                Icons.water_drop_outlined,
                color: AppColors.water,
                size: 18,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Water Intake',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '$current / $target ml',
                style: const TextStyle(
                  color: AppColors.water,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: AppColors.secondaryBackground,
              valueColor: const AlwaysStoppedAnimation(AppColors.water),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final ml in [100, 250, 500])
                ActionChip(
                  label: Text('+$ml ml'),
                  onPressed: () => onAddWater(ml),
                ),
              ActionChip(
                label: const Text('+ Custom'),
                onPressed: onCustomWater,
              ),
            ],
          ),
          if (summary.waterLogs.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: summary.waterLogs.take(4).map((w) {
                return InputChip(
                  label: Text(
                    '${w.amountMl}ml',
                    style: const TextStyle(fontSize: 11),
                  ),
                  onDeleted: () => onDeleteWater(w.id!),
                  visualDensity: VisualDensity.compact,
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

class _SupplementsCard extends StatelessWidget {
  const _SupplementsCard({
    required this.supplements,
    required this.logs,
    required this.onQuickLog,
    required this.onCustom,
    required this.onDeleteLog,
  });

  final List<Supplement> supplements;
  final List<SupplementLog> logs;
  final ValueChanged<Supplement> onQuickLog;
  final VoidCallback onCustom;
  final ValueChanged<int> onDeleteLog;

  @override
  Widget build(BuildContext context) {
    return Container(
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
              const Icon(
                Icons.medication_outlined,
                color: AppColors.dropSet,
                size: 18,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Supplements',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton(onPressed: onCustom, child: const Text('+ Custom')),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: supplements.map((s) {
              final done = logs.any((l) => l.supplementName == s.name);
              return FilterChip(
                label: Text(s.name, style: const TextStyle(fontSize: 12)),
                selected: done,
                selectedColor: AppColors.success.withValues(alpha: 0.2),
                onSelected: (_) => onQuickLog(s),
              );
            }).toList(),
          ),
          if (logs.isNotEmpty) ...[
            const SizedBox(height: 6),
            ...logs.map(
              (l) => Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '✓ ${l.supplementName} (${l.quantity} ${l.unit})',
                    style: const TextStyle(
                      color: AppColors.success,
                      fontSize: 12,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close,
                      size: 15,
                      color: AppColors.secondaryText,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onDeleteLog(l.id!),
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

class _MealCategoryCard extends StatelessWidget {
  const _MealCategoryCard({
    required this.category,
    required this.logs,
    required this.onAddFood,
    required this.onDeleteLog,
  });

  final MealCategory category;
  final List<FoodLog> logs;
  final VoidCallback onAddFood;
  final ValueChanged<int> onDeleteLog;

  @override
  Widget build(BuildContext context) {
    final totalCal = logs.fold<double>(0, (s, l) => s + l.calories);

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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      logs.isEmpty
                          ? 'No foods logged'
                          : '${totalCal.round()} kcal · ${logs.length} items',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onAddFood,
                icon: const Icon(
                  Icons.add_circle_outline,
                  color: AppColors.primaryOrange,
                ),
              ),
            ],
          ),
          if (logs.isNotEmpty) ...[
            const Divider(color: AppColors.border),
            ...logs.map(
              (l) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${l.foodName} (${l.quantity} ${l.unit})',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${l.calories.round()} kcal · P ${l.protein.toStringAsFixed(1)}g · C ${l.carbs.toStringAsFixed(1)}g · F ${l.fats.toStringAsFixed(1)}g',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        size: 18,
                        color: AppColors.secondaryText,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onDeleteLog(l.id!),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
