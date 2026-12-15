import 'enums.dart';

class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.assetPath,
    required this.primaryMuscle,
    required this.secondaryMuscles,
    required this.defaultWeightType,
    required this.isUnilateral,
    required this.dropSetEligible,
    required this.notes,
    this.equipmentType = 'machine',
    this.isCustom = false,
    this.isArchived = false,
    this.customImagePath,
    this.customThumbnailPath,
    this.defaultSets = 3,
    this.defaultRepMin = 8,
    this.defaultRepMax = 12,
    this.defaultRest = '60–90 sec',
    this.defaultDropStages = 1,
  });

  final int id;
  final String name;
  final String assetPath;
  final String primaryMuscle;
  final List<String> secondaryMuscles;
  final WeightMeasurementType defaultWeightType;
  final bool isUnilateral;
  final bool dropSetEligible;
  final String notes;
  final String equipmentType;
  final bool isCustom;
  final bool isArchived;
  final String? customImagePath;
  final String? customThumbnailPath;
  final int defaultSets;
  final int defaultRepMin;
  final int defaultRepMax;
  final String defaultRest;
  final int defaultDropStages;

  Map<String, Object?> toMap() => {
    'id': id,
    'name': name,
    'asset_path': assetPath,
    'primary_muscle': primaryMuscle,
    'secondary_muscles': secondaryMuscles.join(','),
    'default_weight_type': defaultWeightType.dbValue,
    'is_unilateral': isUnilateral ? 1 : 0,
    'drop_set_eligible': dropSetEligible ? 1 : 0,
    'notes': notes,
    'equipment_type': equipmentType,
    'is_custom': isCustom ? 1 : 0,
    'is_archived': isArchived ? 1 : 0,
    'custom_image_path': customImagePath,
    'custom_thumbnail_path': customThumbnailPath,
    'default_sets': defaultSets,
    'default_rep_min': defaultRepMin,
    'default_rep_max': defaultRepMax,
    'default_rest': defaultRest,
    'default_drop_stages': defaultDropStages,
  };

  factory Exercise.fromMap(Map<String, Object?> map) {
    final secondaryRaw = (map['secondary_muscles'] as String? ?? '').trim();
    return Exercise(
      id: map['id'] as int,
      name: map['name'] as String,
      assetPath: map['asset_path'] as String,
      primaryMuscle: map['primary_muscle'] as String,
      secondaryMuscles: secondaryRaw.isEmpty
          ? const []
          : secondaryRaw.split(',').map((e) => e.trim()).toList(),
      defaultWeightType: WeightMeasurementType.fromDbValue(
        map['default_weight_type'] as String,
      ),
      isUnilateral: (map['is_unilateral'] as int? ?? 0) == 1,
      dropSetEligible: (map['drop_set_eligible'] as int? ?? 0) == 1,
      notes: map['notes'] as String? ?? '',
      equipmentType: (map['equipment_type'] as String?) ?? 'machine',
      isCustom: (map['is_custom'] as int? ?? 0) == 1,
      isArchived: (map['is_archived'] as int? ?? 0) == 1,
      customImagePath: map['custom_image_path'] as String?,
      customThumbnailPath: map['custom_thumbnail_path'] as String?,
      defaultSets: (map['default_sets'] as int?) ?? 3,
      defaultRepMin: (map['default_rep_min'] as int?) ?? 8,
      defaultRepMax: (map['default_rep_max'] as int?) ?? 12,
      defaultRest: (map['default_rest'] as String?) ?? '60–90 sec',
      defaultDropStages: (map['default_drop_stages'] as int?) ?? 1,
    );
  }
}
