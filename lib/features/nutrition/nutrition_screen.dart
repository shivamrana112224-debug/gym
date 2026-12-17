import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/nutrition_models.dart';
import 'nutrition_goals_screen.dart';

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  String? _syncedKey;

  @override
  void dispose() {
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    super.dispose();
  }

  void _syncControllersIfNeeded(DailyNutritionSummary summary) {
    final key =
        '${summary.date}_${summary.totalProtein.round()}_${summary.totalCarbs.round()}_${summary.totalFats.round()}';
    if (_syncedKey == key) return;
    _syncedKey = key;
    _proteinCtrl.text = summary.totalProtein > 0
        ? summary.totalProtein.toStringAsFixed(0)
        : '';
    _carbsCtrl.text = summary.totalCarbs > 0
        ? summary.totalCarbs.toStringAsFixed(0)
        : '';
    _fatsCtrl.text = summary.totalFats > 0
        ? summary.totalFats.toStringAsFixed(0)
        : '';
  }

  void _shiftDate(String currentStr, int deltaDays) {
    final dt = DateTime.tryParse(currentStr) ?? DateTime.now();
    final next = dt.add(Duration(days: deltaDays));
    _syncedKey = null;
    ref.read(nutritionSelectedDateProvider.notifier).state = DateFormat(
      'yyyy-MM-dd',
    ).format(next);
  }

  Future<void> _saveManualMacros(String dateStr) async {
    FocusScope.of(context).unfocus();
    final p = double.tryParse(_proteinCtrl.text.trim()) ?? 0;
    final c = double.tryParse(_carbsCtrl.text.trim()) ?? 0;
    final f = double.tryParse(_fatsCtrl.text.trim()) ?? 0;

    await ref
        .read(nutritionRepositoryProvider)
        .saveManualDailyMacros(
          date: dateStr,
          protein: p.clamp(0, 1000),
          carbs: c.clamp(0, 2000),
          fats: f.clamp(0, 1000),
        );
    _syncedKey = null;
    ref.read(nutritionDataVersionProvider.notifier).state++;
    if (mounted) {
      HapticFeedback.lightImpact();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Today's macros updated.")));
    }
  }

  Future<void> _showWaterSheet(
    BuildContext context,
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
                    _addCustomSupplement(context, dateStr);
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

  Future<void> _addCustomSupplement(BuildContext context, String date) async {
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
  Widget build(BuildContext context) {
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
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nutrition',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Track your daily intake & stay on target.',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          ref.read(bottomTabIndexProvider.notifier).state = 3;
                        },
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppColors.cardBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.border,
                              width: 0.85,
                            ),
                          ),
                          child: const Icon(
                            Icons.bar_chart_rounded,
                            size: 20,
                            color: AppColors.primaryOrange,
                          ),
                        ),
                      ),
                      if (summaryAsync.valueOrNull != null) ...[
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => NutritionGoalsScreen(
                                currentGoal: summaryAsync.valueOrNull!.goal,
                              ),
                            ),
                          ),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.cardBackground,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: AppColors.border,
                                width: 0.85,
                              ),
                            ),
                            child: const Icon(
                              Icons.settings_outlined,
                              size: 20,
                              color: AppColors.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border, width: 0.85),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left),
                          onPressed: () => _shiftDate(dateStr, -1),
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
                              _syncedKey = null;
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
                          onPressed: () => _shiftDate(dateStr, 1),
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
                  _syncControllersIfNeeded(summary);
                  return ListView(
                    key: const PageStorageKey('nutrition_scroll'),
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                    children: [
                      _CalorieAndMacroCard(summary: summary),
                      const SizedBox(height: 12),
                      _ManualIntakeCard(
                        proteinCtrl: _proteinCtrl,
                        carbsCtrl: _carbsCtrl,
                        fatsCtrl: _fatsCtrl,
                        onUpdate: () => _saveManualMacros(dateStr),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _WaterCompactCard(
                              summary: summary,
                              onTap: () =>
                                  _showWaterSheet(context, dateStr, summary),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _SupplementsCompactCard(
                              logs: summary.supplementLogs,
                              onTap: () => _showSupplementSheet(
                                context,
                                dateStr,
                                supplements,
                                summary.supplementLogs,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        "Today's Overview",
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _TodaysOverviewCard(summary: summary),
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 500),
            builder: (_, val, __) => SizedBox(
              width: 94,
              height: 94,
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
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(
                        text: remaining >= 0
                            ? NumberFormat('#,###').format(remaining)
                            : NumberFormat('#,###').format(remaining.abs()),
                        style: TextStyle(
                          color: remaining >= 0
                              ? AppColors.primaryOrange
                              : AppColors.push,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: remaining >= 0
                            ? ' kcal remaining'
                            : ' kcal over target',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                _macroRow(
                  icon: Icons.fitness_center_rounded,
                  label: 'Protein',
                  val: summary.totalProtein,
                  target: summary.goal.proteinTarget,
                  color: AppColors.protein,
                ),
                const SizedBox(height: 8),
                _macroRow(
                  icon: Icons.grain_rounded,
                  label: 'Carbs',
                  val: summary.totalCarbs,
                  target: summary.goal.carbsTarget,
                  color: AppColors.carbs,
                ),
                const SizedBox(height: 8),
                _macroRow(
                  icon: Icons.water_drop_outlined,
                  label: 'Fats',
                  val: summary.totalFats,
                  target: summary.goal.fatsTarget,
                  color: AppColors.fats,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroRow({
    required IconData icon,
    required String label,
    required double val,
    required double target,
    required Color color,
  }) {
    final pct = target > 0 ? (val / target).clamp(0.0, 1.0) : 0.0;
    return Row(
      children: [
        Icon(icon, color: color, size: 15),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${val.toStringAsFixed(0)} / ${target.round()} g',
                    style: TextStyle(
                      color: color,
                      fontSize: 11.5,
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
                  minHeight: 4,
                  backgroundColor: AppColors.secondaryBackground,
                  valueColor: AlwaysStoppedAnimation(color),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ManualIntakeCard extends StatelessWidget {
  const _ManualIntakeCard({
    required this.proteinCtrl,
    required this.carbsCtrl,
    required this.fatsCtrl,
    required this.onUpdate,
  });

  final TextEditingController proteinCtrl;
  final TextEditingController carbsCtrl;
  final TextEditingController fatsCtrl;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border, width: 0.9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.edit_outlined,
                color: AppColors.primaryOrange,
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Add Today's Intake",
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      "Enter total macros you've eaten so far",
                      style: TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _macroInputBox(
                  label: 'Protein (g)',
                  controller: proteinCtrl,
                  color: AppColors.protein,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _macroInputBox(
                  label: 'Carbs (g)',
                  controller: carbsCtrl,
                  color: AppColors.carbs,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _macroInputBox(
                  label: 'Fats (g)',
                  controller: fatsCtrl,
                  color: AppColors.fats,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: onUpdate,
              style: ElevatedButton.styleFrom(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              icon: const Icon(Icons.check, size: 19),
              label: const Text(
                'Update',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroInputBox({
    required String label,
    required TextEditingController controller,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: color.withValues(alpha: 0.32), width: 1),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
            decoration: const InputDecoration(
              hintText: '0',
              hintStyle: TextStyle(
                color: AppColors.primaryText,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              isDense: true,
              contentPadding: EdgeInsets.symmetric(vertical: 4),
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

class _WaterCompactCard extends StatelessWidget {
  const _WaterCompactCard({required this.summary, required this.onTap});

  final DailyNutritionSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final target = summary.goal.waterMlTarget;
    final current = summary.totalWaterMl;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border, width: 0.85),
        ),
        child: Row(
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
      ),
    );
  }
}

class _TodaysOverviewCard extends StatelessWidget {
  const _TodaysOverviewCard({required this.summary});

  final DailyNutritionSummary summary;

  @override
  Widget build(BuildContext context) {
    final cal = summary.totalCalories.round();
    final calTarget = summary.goal.caloriesTarget.round().clamp(1, 10000);
    final pro = summary.totalProtein.round();
    final proTarget = summary.goal.proteinTarget.round().clamp(1, 1000);
    final carb = summary.totalCarbs.round();
    final carbTarget = summary.goal.carbsTarget.round().clamp(1, 2000);
    final fat = summary.totalFats.round();
    final fatTarget = summary.goal.fatsTarget.round().clamp(1, 1000);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        children: [
          _overviewRow(
            icon: Icons.local_fire_department_rounded,
            label: 'Calories',
            valueText:
                '${NumberFormat('#,###').format(cal)} / ${NumberFormat('#,###').format(calTarget)} kcal',
            ratio: cal / calTarget,
            color: AppColors.primaryOrange,
          ),
          const SizedBox(height: 12),
          _overviewRow(
            icon: Icons.fitness_center_rounded,
            label: 'Protein',
            valueText: '$pro / $proTarget g',
            ratio: pro / proTarget,
            color: AppColors.protein,
          ),
          const SizedBox(height: 12),
          _overviewRow(
            icon: Icons.grain_rounded,
            label: 'Carbs',
            valueText: '$carb / $carbTarget g',
            ratio: carb / carbTarget,
            color: AppColors.carbs,
          ),
          const SizedBox(height: 12),
          _overviewRow(
            icon: Icons.water_drop_rounded,
            label: 'Fats',
            valueText: '$fat / $fatTarget g',
            ratio: fat / fatTarget,
            color: AppColors.fats,
          ),
        ],
      ),
    );
  }

  Widget _overviewRow({
    required IconData icon,
    required String label,
    required String valueText,
    required double ratio,
    required Color color,
  }) {
    final pct = (ratio * 100).round();
    final clamped = ratio.clamp(0.0, 1.0);

    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$pct%',
                    style: TextStyle(
                      color: pct > 100
                          ? AppColors.error
                          : AppColors.secondaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                valueText,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 11.5,
                ),
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: clamped,
                  minHeight: 5,
                  backgroundColor: AppColors.elevatedSurface,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    pct > 100 ? AppColors.error : color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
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
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: AppColors.border, width: 0.85),
        ),
        child: Row(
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
                  if (logs.isNotEmpty)
                    Text(
                      '${logs.length} logged',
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
      ),
    );
  }
}
