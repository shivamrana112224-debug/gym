import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/nutrition_models.dart';

class NutritionGoalsScreen extends ConsumerStatefulWidget {
  const NutritionGoalsScreen({super.key, required this.currentGoal});

  final NutritionGoal currentGoal;

  @override
  ConsumerState<NutritionGoalsScreen> createState() =>
      _NutritionGoalsScreenState();
}

class _NutritionGoalsScreenState extends ConsumerState<NutritionGoalsScreen> {
  late String _goalType;
  late final TextEditingController _calCtrl;
  late final TextEditingController _proCtrl;
  late final TextEditingController _carbCtrl;
  late final TextEditingController _fatCtrl;
  late final TextEditingController _fibCtrl;
  late final TextEditingController _waterCtrl;

  // Optional estimator fields
  final _ageCtrl = TextEditingController(text: '27');
  final _heightCtrl = TextEditingController(text: '166');
  final _weightCtrl = TextEditingController(text: '62');
  String _sex = 'male';
  double _activity = 1.45;
  bool _isEstimated = false;
  int? _estimatedMaintenance;
  int? _estimatedTarget;

  static const _goalTypes = [
    ('muscle_gain', 'Muscle Gain'),
    ('fat_loss', 'Fat Loss'),
    ('maintenance', 'Maintenance'),
    ('recomp', 'Body Recomposition'),
    ('custom', 'Custom'),
  ];

  @override
  void initState() {
    super.initState();
    final g = widget.currentGoal;
    _goalType = g.goalType;
    _calCtrl = TextEditingController(text: g.caloriesTarget.round().toString());
    _proCtrl = TextEditingController(text: g.proteinTarget.round().toString());
    _carbCtrl = TextEditingController(text: g.carbsTarget.round().toString());
    _fatCtrl = TextEditingController(text: g.fatsTarget.round().toString());
    _fibCtrl = TextEditingController(text: g.fiberTarget.round().toString());
    _waterCtrl = TextEditingController(text: g.waterMlTarget.toString());
    _isEstimated = g.isEstimated;
  }

  @override
  void dispose() {
    _calCtrl.dispose();
    _proCtrl.dispose();
    _carbCtrl.dispose();
    _fatCtrl.dispose();
    _fibCtrl.dispose();
    _waterCtrl.dispose();
    _ageCtrl.dispose();
    _heightCtrl.dispose();
    _weightCtrl.dispose();
    super.dispose();
  }

  String _formatNumber(int value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) {
        buf.write(',');
      }
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _goalLabel(String goalType) {
    for (final gt in _goalTypes) {
      if (gt.$1 == goalType) return gt.$2;
    }
    return 'Custom';
  }

  void _calculateEstimate() {
    final age = double.tryParse(_ageCtrl.text.trim()) ?? 27;
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 166;
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 62;

    final est = estimateNutritionTargets(
      weightKg: w,
      heightCm: h,
      ageYears: age,
      sex: _sex,
      activityMultiplier: _activity,
      goalType: _goalType,
    );

    setState(() {
      _estimatedMaintenance = est.maintenanceCalories;
      _estimatedTarget = est.targetCalories;
      _calCtrl.text = est.targetCalories.toString();
      _proCtrl.text = est.proteinG.toString();
      _carbCtrl.text = est.carbsG.toString();
      _fatCtrl.text = est.fatG.toString();
      _fibCtrl.text = est.fiberG.toString();
      _isEstimated = true;
    });
  }

  Future<void> _save() async {
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final goal = NutritionGoal(
      goalType: _goalType,
      caloriesTarget: double.tryParse(_calCtrl.text.trim()) ?? 2500,
      proteinTarget: double.tryParse(_proCtrl.text.trim()) ?? 150,
      carbsTarget: double.tryParse(_carbCtrl.text.trim()) ?? 300,
      fatsTarget: double.tryParse(_fatCtrl.text.trim()) ?? 75,
      fiberTarget: double.tryParse(_fibCtrl.text.trim()) ?? 30,
      waterMlTarget: int.tryParse(_waterCtrl.text.trim()) ?? 3000,
      effectiveDate: today,
      isEstimated: _isEstimated,
      createdAt: DateTime.now().toIso8601String(),
    );
    await ref.read(nutritionRepositoryProvider).saveNutritionGoal(goal);
    ref.read(nutritionDataVersionProvider.notifier).state++;
    if (mounted) Navigator.pop(context, true);
  }

  Widget _buildSummaryCard() {
    final age = double.tryParse(_ageCtrl.text.trim()) ?? 27;
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 166;
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 62;
    final preview = estimateNutritionTargets(
      weightKg: w,
      heightCm: h,
      ageYears: age,
      sex: _sex,
      activityMultiplier: _activity,
      goalType: _goalType,
    );
    final maint = _estimatedMaintenance ?? preview.maintenanceCalories;
    final target =
        int.tryParse(_calCtrl.text.trim()) ??
        _estimatedTarget ??
        preview.targetCalories;
    final pro = int.tryParse(_proCtrl.text.trim()) ?? preview.proteinG;
    final carb = int.tryParse(_carbCtrl.text.trim()) ?? preview.carbsG;
    final fat = int.tryParse(_fatCtrl.text.trim()) ?? preview.fatG;

    final wStr = w % 1 == 0 ? w.toInt().toString() : w.toStringAsFixed(1);
    final hStr = h.toInt().toString();
    final ageStr = age.toInt().toString();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryOrange.withValues(alpha: 0.14),
            AppColors.cardBackground,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${_goalLabel(_goalType)} · $wStr kg · $hStr cm · $ageStr years',
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.secondaryBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Maintenance',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatNumber(maint)} kcal',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryOrange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.primaryOrange.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Daily target',
                        style: TextStyle(
                          color: AppColors.primaryOrange,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_formatNumber(target)} kcal',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _macroPill('Protein', '$pro g', const Color(0xFF22C55E)),
              const SizedBox(width: 6),
              _macroPill('Carbs', '$carb g', const Color(0xFFFFC107)),
              const SizedBox(width: 6),
              _macroPill('Fat', '$fat g', const Color(0xFFA855F7)),
              const SizedBox(width: 6),
              _macroPill('Fiber', '30–35 g', const Color(0xFF38BDF8)),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Estimated targets; manually adjustable',
            style: TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.secondaryBackground.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: const Text(
              'Important: The 1.45 multiplier is a practical starting estimate for desk-job users who train regularly. Actual maintenance calories should be refined using weight and nutrition history. Smaller calorie surpluses also help limit unnecessary fat gain during resistance training.',
              style: TextStyle(
                color: AppColors.secondaryText,
                fontSize: 11,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _macroPill(String label, String value, Color accent) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _macroInputDecoration(String label, Color accent) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: accent, fontWeight: FontWeight.w600),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent.withValues(alpha: 0.45)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: accent, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Nutrition & Hydration Goals')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _goalTypes.map((gt) {
                final selected = _goalType == gt.$1;
                return ChoiceChip(
                  label: Text(
                    gt.$2,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.primaryText,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                  selected: selected,
                  selectedColor: AppColors.primaryOrange,
                  backgroundColor: AppColors.cardBackground,
                  side: BorderSide(
                    color: selected
                        ? AppColors.primaryOrange
                        : AppColors.border,
                  ),
                  onSelected: (_) => setState(() => _goalType = gt.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            _buildSummaryCard(),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Daily Targets (Manual Override)',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _calCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Calories (kcal)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _waterCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Water (ml)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _proCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _macroInputDecoration(
                            'Protein (g)',
                            const Color(0xFF22C55E),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _carbCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _macroInputDecoration(
                            'Carbs (g)',
                            const Color(0xFFFFC107),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _fatCtrl,
                          keyboardType: TextInputType.number,
                          decoration: _macroInputDecoration(
                            'Fats (g)',
                            const Color(0xFFA855F7),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _fibCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Fiber (g) — target 30–35 g',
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
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Target Estimator (Mifflin-St Jeor)',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Uses realistic desk-job + training activity multipliers. Tap Calculate to update targets above.',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ageCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Age'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _heightCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Height (cm)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _weightCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Weight (kg)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: DropdownButtonFormField<String>(
                          initialValue: _sex,
                          isExpanded: true,
                          dropdownColor: AppColors.cardBackground,
                          decoration: const InputDecoration(labelText: 'Sex'),
                          items: const [
                            DropdownMenuItem(
                              value: 'male',
                              child: Text('Male'),
                            ),
                            DropdownMenuItem(
                              value: 'female',
                              child: Text('Female'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _sex = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: DropdownButtonFormField<double>(
                          initialValue: _activity,
                          isExpanded: true,
                          dropdownColor: AppColors.cardBackground,
                          decoration: const InputDecoration(
                            labelText: 'Activity',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 1.2,
                              child: Text('1.20 · Sedentary'),
                            ),
                            DropdownMenuItem(
                              value: 1.35,
                              child: Text('1.35 · Desk + Light (1–3d)'),
                            ),
                            DropdownMenuItem(
                              value: 1.45,
                              child: Text('1.45 · Desk Job + 6d PPL'),
                            ),
                            DropdownMenuItem(
                              value: 1.55,
                              child: Text('1.55 · Active Job + Gym'),
                            ),
                            DropdownMenuItem(
                              value: 1.7,
                              child: Text('1.70 · Very Active'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _activity = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: OutlinedButton.icon(
                      onPressed: _calculateEstimate,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryOrange,
                        side: const BorderSide(color: AppColors.primaryOrange),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: const Icon(Icons.calculate_outlined, size: 18),
                      label: const Text(
                        'Calculate Estimated Targets',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryOrange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Save Nutrition Goals',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

({
  int maintenanceCalories,
  int targetCalories,
  int proteinG,
  int carbsG,
  int fatG,
  int fiberG,
})
estimateNutritionTargets({
  required double weightKg,
  required double heightCm,
  required double ageYears,
  required String sex,
  required double activityMultiplier,
  required String goalType,
}) {
  // Mifflin-St Jeor BMR with practical desk-job + training multiplier.
  final bmr =
      (10 * weightKg) +
      (6.25 * heightCm) -
      (5 * ageYears) +
      (sex == 'male' ? 5 : -161);
  final tdee = bmr * activityMultiplier;
  final maintenance = tdee.round().clamp(1200, 5000);

  double targetCal = tdee;
  if (goalType == 'muscle_gain') targetCal += 185;
  if (goalType == 'fat_loss') targetCal -= 350;
  if (goalType == 'recomp') targetCal -= 100;
  final target = targetCal.round().clamp(1200, 5000);

  // ~2.0 g/kg rounded up to nearest 5g (e.g. 62 kg -> 125 g).
  final pro = ((weightKg * 2.0) / 5).ceil() * 5;
  final fat = ((target * 0.2625) / 9).round();
  final carb = ((target - (pro * 4) - (fat * 9)) / 4).clamp(50, 700).round();

  return (
    maintenanceCalories: maintenance,
    targetCalories: target,
    proteinG: pro,
    carbsG: carb,
    fatG: fat,
    fiberG: 32,
  );
}
