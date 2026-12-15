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
  final _ageCtrl = TextEditingController(text: '24');
  final _heightCtrl = TextEditingController(text: '175');
  final _weightCtrl = TextEditingController(text: '70');
  String _sex = 'male';
  double _activity = 1.55;
  bool _isEstimated = false;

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

  void _calculateEstimate() {
    final age = double.tryParse(_ageCtrl.text.trim()) ?? 25;
    final h = double.tryParse(_heightCtrl.text.trim()) ?? 175;
    final w = double.tryParse(_weightCtrl.text.trim()) ?? 70;

    // Mifflin-St Jeor estimate
    final bmr = (10 * w) + (6.25 * h) - (5 * age) + (_sex == 'male' ? 5 : -161);
    final tdee = bmr * _activity;
    double targetCal = tdee;
    if (_goalType == 'muscle_gain') targetCal += 300;
    if (_goalType == 'fat_loss') targetCal -= 400;
    if (_goalType == 'recomp') targetCal -= 100;
    targetCal = targetCal.clamp(1200, 5000);

    final pro = (w * 2.0).round();
    final fat = ((targetCal * 0.25) / 9).round();
    final carb = ((targetCal - (pro * 4) - (fat * 9)) / 4)
        .clamp(50, 700)
        .round();

    setState(() {
      _calCtrl.text = targetCal.round().toString();
      _proCtrl.text = pro.toString();
      _carbCtrl.text = carb.toString();
      _fatCtrl.text = fat.toString();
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
                return ChoiceChip(
                  label: Text(gt.$2),
                  selected: _goalType == gt.$1,
                  selectedColor: AppColors.primaryOrange,
                  onSelected: (_) => setState(() => _goalType = gt.$1),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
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
                  const SizedBox(height: 10),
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
                          decoration: const InputDecoration(
                            labelText: 'Protein (g)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _carbCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Carbs (g)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _fatCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Fats (g)',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _fibCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Fiber (g)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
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
                    'Optional Target Estimator (Estimate Only)',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Values calculated here are general estimates, not medical advice. You can override any number above.',
                    style: TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 10),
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
                          keyboardType: TextInputType.number,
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
                        child: DropdownButtonFormField<String>(
                          initialValue: _sex,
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
                        child: DropdownButtonFormField<double>(
                          initialValue: _activity,
                          dropdownColor: AppColors.cardBackground,
                          decoration: const InputDecoration(
                            labelText: 'Activity',
                          ),
                          items: const [
                            DropdownMenuItem(
                              value: 1.2,
                              child: Text('Sedentary'),
                            ),
                            DropdownMenuItem(
                              value: 1.375,
                              child: Text('Light (1–3d)'),
                            ),
                            DropdownMenuItem(
                              value: 1.55,
                              child: Text('Moderate (3–5d)'),
                            ),
                            DropdownMenuItem(
                              value: 1.725,
                              child: Text('High (6d PPL)'),
                            ),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _activity = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _calculateEstimate,
                      child: const Text('Calculate Estimated Targets'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _save,
                child: const Text('Save Nutrition Goals'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
