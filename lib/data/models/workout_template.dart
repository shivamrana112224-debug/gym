import 'enums.dart';
import 'exercise.dart';

class WorkoutTemplate {
  const WorkoutTemplate({
    required this.id,
    required this.weekday,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.targetMuscles,
    required this.estimatedDurationLabel,
  });

  final int id;
  final int weekday; // 1 = Monday .. 7 = Sunday
  final String name;
  final String subtitle;
  final WorkoutCategory category;
  final String targetMuscles;
  final String estimatedDurationLabel;

  bool get isRestDay => category == WorkoutCategory.rest;

  Map<String, Object?> toMap() => {
    'id': id,
    'weekday': weekday,
    'name': name,
    'subtitle': subtitle,
    'category': category.dbValue,
    'target_muscles': targetMuscles,
    'estimated_duration_label': estimatedDurationLabel,
  };

  factory WorkoutTemplate.fromMap(Map<String, Object?> map) {
    return WorkoutTemplate(
      id: map['id'] as int,
      weekday: map['weekday'] as int,
      name: map['name'] as String,
      subtitle: map['subtitle'] as String,
      category: WorkoutCategory.fromDbValue(map['category'] as String),
      targetMuscles: map['target_muscles'] as String,
      estimatedDurationLabel:
          map['estimated_duration_label'] as String? ?? '~45-60 min',
    );
  }
}

class WorkoutTemplateExercise {
  const WorkoutTemplateExercise({
    required this.id,
    required this.templateId,
    required this.exerciseId,
    required this.sortOrder,
    required this.prescribedSets,
    required this.repRangeMin,
    required this.repRangeMax,
    required this.restReference,
    required this.dropSetEligible,
    this.exercise,
  });

  final int id;
  final int templateId;
  final int exerciseId;
  final int sortOrder;
  final int prescribedSets;
  final int repRangeMin;
  final int repRangeMax;
  final String restReference;
  final bool dropSetEligible;
  final Exercise? exercise;

  String get repRangeLabel {
    final base = '$repRangeMin–$repRangeMax reps';
    if (exercise?.isUnilateral == true) {
      return '$repRangeMin–$repRangeMax / leg';
    }
    return base;
  }

  Map<String, Object?> toMap() => {
    'id': id,
    'template_id': templateId,
    'exercise_id': exerciseId,
    'sort_order': sortOrder,
    'prescribed_sets': prescribedSets,
    'rep_range_min': repRangeMin,
    'rep_range_max': repRangeMax,
    'rest_reference': restReference,
    'drop_set_eligible': dropSetEligible ? 1 : 0,
  };

  factory WorkoutTemplateExercise.fromMap(
    Map<String, Object?> map, {
    Exercise? exercise,
  }) {
    return WorkoutTemplateExercise(
      id: map['id'] as int,
      templateId: map['template_id'] as int,
      exerciseId: map['exercise_id'] as int,
      sortOrder: map['sort_order'] as int,
      prescribedSets: map['prescribed_sets'] as int,
      repRangeMin: map['rep_range_min'] as int,
      repRangeMax: map['rep_range_max'] as int,
      restReference: map['rest_reference'] as String,
      dropSetEligible: (map['drop_set_eligible'] as int? ?? 0) == 1,
      exercise: exercise,
    );
  }
}
