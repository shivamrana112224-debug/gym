import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/enums.dart';
import '../../data/models/exercise.dart';

class EditExerciseScreen extends ConsumerStatefulWidget {
  const EditExerciseScreen({super.key, this.existingExercise});

  final Exercise? existingExercise;

  @override
  ConsumerState<EditExerciseScreen> createState() => _EditExerciseScreenState();
}

class _EditExerciseScreenState extends ConsumerState<EditExerciseScreen> {
  final _picker = ImagePicker();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _secondaryCtrl;
  late final TextEditingController _restCtrl;
  late final TextEditingController _notesCtrl;

  late String _primaryMuscle;
  late String _equipmentType;
  late WeightMeasurementType _weightType;
  late bool _isUnilateral;
  late bool _dropSetEligible;
  late int _sets;
  late int _repMin;
  late int _repMax;

  File? _pickedImageFile;
  bool _clearCustomImage = false;
  bool _saving = false;

  static const _muscles = [
    'Chest',
    'Back / Lats',
    'Shoulders',
    'Biceps',
    'Triceps',
    'Quads',
    'Hamstrings',
    'Glutes',
    'Calves',
    'Core',
  ];

  static const _equipment = [
    'barbell',
    'dumbbell',
    'cable',
    'machine',
    'bodyweight',
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existingExercise;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _secondaryCtrl = TextEditingController(
      text: e?.secondaryMuscles.join(', ') ?? '',
    );
    _restCtrl = TextEditingController(text: e?.defaultRest ?? '60–90 sec');
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _primaryMuscle = e?.primaryMuscle ?? 'Chest';
    if (!_muscles.contains(_primaryMuscle)) {
      _primaryMuscle = _muscles.first;
    }
    _equipmentType = e?.equipmentType ?? 'machine';
    _weightType = e?.defaultWeightType ?? WeightMeasurementType.machineWeight;
    _isUnilateral = e?.isUnilateral ?? false;
    _dropSetEligible = e?.dropSetEligible ?? false;
    _sets = e?.defaultSets ?? 3;
    _repMin = e?.defaultRepMin ?? 8;
    _repMax = e?.defaultRepMax ?? 12;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _secondaryCtrl.dispose();
    _restCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
    );
    if (picked != null) {
      setState(() {
        _pickedImageFile = File(picked.path);
        _clearCustomImage = false;
      });
    }
  }

  Future<void> _save() async {
    if (_nameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an exercise name.')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(planRepositoryProvider);
      final secondary = _secondaryCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();

      if (widget.existingExercise == null) {
        await repo.createCustomExercise(
          name: _nameCtrl.text.trim(),
          primaryMuscle: _primaryMuscle,
          secondaryMuscles: secondary,
          equipmentType: _equipmentType,
          defaultWeightType: _weightType,
          isUnilateral: _isUnilateral,
          dropSetEligible: _dropSetEligible,
          defaultSets: _sets,
          defaultRepMin: _repMin,
          defaultRepMax: _repMax,
          defaultRest: _restCtrl.text.trim(),
          notes: _notesCtrl.text.trim(),
          imageFile: _pickedImageFile,
        );
      } else {
        final ex = widget.existingExercise!;
        await repo.updateExercise(
          Exercise(
            id: ex.id,
            name: _nameCtrl.text.trim(),
            assetPath: ex.assetPath,
            primaryMuscle: _primaryMuscle,
            secondaryMuscles: secondary,
            defaultWeightType: _weightType,
            isUnilateral: _isUnilateral,
            dropSetEligible: _dropSetEligible,
            notes: _notesCtrl.text.trim(),
            equipmentType: _equipmentType,
            isCustom: ex.isCustom,
            isArchived: ex.isArchived,
            customImagePath: ex.customImagePath,
            customThumbnailPath: ex.customThumbnailPath,
            defaultSets: _sets,
            defaultRepMin: _repMin,
            defaultRepMax: _repMax,
            defaultRest: _restCtrl.text.trim(),
            defaultDropStages: ex.defaultDropStages,
          ),
          newImageFile: _pickedImageFile,
          clearCustomImage: _clearCustomImage,
        );
      }
      ref.read(planDataVersionProvider.notifier).state++;
      ref.read(workoutDataVersionProvider.notifier).state++;
      if (mounted) Navigator.pop(context, true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ex = widget.existingExercise;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(ex == null ? 'Add Custom Exercise' : 'Edit Exercise'),
        actions: [
          if (ex != null)
            IconButton(
              icon: const Icon(Icons.copy_outlined),
              tooltip: 'Duplicate',
              onPressed: () async {
                await ref.read(planRepositoryProvider).duplicateExercise(ex);
                ref.read(planDataVersionProvider.notifier).state++;
                ref.read(workoutDataVersionProvider.notifier).state++;
                if (context.mounted) Navigator.pop(context, true);
              },
            ),
          if (ex != null && ex.isCustom)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: AppColors.push),
              tooltip: 'Delete / Archive',
              onPressed: () async {
                await ref
                    .read(planRepositoryProvider)
                    .archiveOrDeleteExercise(ex.id);
                ref.read(planDataVersionProvider.notifier).state++;
                ref.read(workoutDataVersionProvider.notifier).state++;
                if (context.mounted) Navigator.pop(context, true);
              },
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildImagePickerCard(ex),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(labelText: 'Exercise Name'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _primaryMuscle,
              dropdownColor: AppColors.cardBackground,
              decoration: const InputDecoration(
                labelText: 'Primary Muscle Group',
              ),
              items: _muscles
                  .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _primaryMuscle = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _secondaryCtrl,
              decoration: const InputDecoration(
                labelText: 'Secondary Muscles (comma separated)',
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _equipmentType,
              dropdownColor: AppColors.cardBackground,
              decoration: const InputDecoration(labelText: 'Equipment Type'),
              items: _equipment
                  .map(
                    (eq) => DropdownMenuItem(
                      value: eq,
                      child: Text(eq[0].toUpperCase() + eq.substring(1)),
                    ),
                  )
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _equipmentType = v);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<WeightMeasurementType>(
              initialValue: _weightType,
              dropdownColor: AppColors.cardBackground,
              decoration: const InputDecoration(
                labelText: 'Weight Measurement Type',
              ),
              items: WeightMeasurementType.values
                  .map((w) => DropdownMenuItem(value: w, child: Text(w.label)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _weightType = v);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _stepper('Target Sets', _sets, (v) {
                    setState(() => _sets = v.clamp(1, 20));
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _stepper('Min Reps', _repMin, (v) {
                    setState(() {
                      _repMin = v.clamp(1, 50);
                      if (_repMax < _repMin) _repMax = _repMin;
                    });
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _stepper('Max Reps', _repMax, (v) {
                    setState(() => _repMax = v.clamp(_repMin, 100));
                  }),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _restCtrl,
              decoration: const InputDecoration(
                labelText: 'Rest Reference (informational)',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Unilateral (per arm / per leg)'),
              value: _isUnilateral,
              onChanged: (v) => setState(() => _isUnilateral = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Enable Drop Sets by Default'),
              value: _dropSetEligible,
              onChanged: (v) => setState(() => _dropSetEligible = v),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Form Instructions'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving...' : 'Save Exercise'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepper(String label, int val, ValueChanged<int> onChanged) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              InkWell(
                onTap: () => onChanged(val - 1),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.remove, size: 16),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '$val',
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              InkWell(
                onTap: () => onChanged(val + 1),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.add, size: 16),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildImagePickerCard(Exercise? ex) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: _pickedImageFile != null
                ? Image.file(_pickedImageFile!, fit: BoxFit.cover)
                : Image.asset(
                    ex?.assetPath ?? 'assets/exercises/default_exercise.webp',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Image.asset(
                      'assets/exercises/default_exercise.webp',
                      fit: BoxFit.contain,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Exercise Illustration',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _pickImage,
                      child: const Text('Choose Image'),
                    ),
                    if (_pickedImageFile != null || ex?.customImagePath != null)
                      TextButton(
                        onPressed: () => setState(() {
                          _pickedImageFile = null;
                          _clearCustomImage = true;
                        }),
                        child: const Text('Reset Default'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
