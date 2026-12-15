import 'exercise.dart';

class WorkoutPlan {
  const WorkoutPlan({
    required this.id,
    required this.name,
    required this.description,
    required this.isDefaultBuiltin,
    required this.isActive,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
    this.days = const [],
  });

  final int id;
  final String name;
  final String description;
  final bool isDefaultBuiltin;
  final bool isActive;
  final int version;
  final String createdAt;
  final String updatedAt;
  final List<WorkoutDay> days;

  int get totalWorkoutDays => days.where((d) => !d.isRestDay).length;
  int get totalExercises =>
      days.fold(0, (sum, d) => sum + (d.isRestDay ? 0 : d.exercises.length));
  int get totalSets => days.fold(
    0,
    (sum, d) =>
        sum +
        (d.isRestDay ? 0 : d.exercises.fold(0, (s, e) => s + e.prescribedSets)),
  );
}

class WorkoutDay {
  const WorkoutDay({
    required this.id,
    required this.planId,
    required this.weekday,
    required this.name,
    required this.subtitle,
    required this.category,
    required this.targetMuscles,
    required this.estimatedDurationLabel,
    required this.isRestDay,
    this.exercises = const [],
  });

  final int id;
  final int planId;
  final int weekday;
  final String name;
  final String subtitle;
  final String category;
  final String targetMuscles;
  final String estimatedDurationLabel;
  final bool isRestDay;
  final List<PlanDayExercise> exercises;

  int get totalSets =>
      isRestDay ? 0 : exercises.fold(0, (s, e) => s + e.prescribedSets);
}

class PlanDayExercise {
  const PlanDayExercise({
    required this.id,
    required this.dayId,
    required this.exerciseId,
    required this.sortOrder,
    required this.prescribedSets,
    required this.repRangeMin,
    required this.repRangeMax,
    required this.restReference,
    required this.dropSetEligible,
    required this.defaultDropStages,
    required this.exercise,
  });

  final int id;
  final int dayId;
  final int exerciseId;
  final int sortOrder;
  final int prescribedSets;
  final int repRangeMin;
  final int repRangeMax;
  final String restReference;
  final bool dropSetEligible;
  final int defaultDropStages;
  final Exercise exercise;

  String get repRangeLabel => exercise.isUnilateral
      ? '$repRangeMin–$repRangeMax / leg'
      : '$repRangeMin–$repRangeMax reps';
}
