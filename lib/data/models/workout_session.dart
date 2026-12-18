import 'enums.dart';
import 'exercise.dart';
import 'workout_template.dart';

class WorkoutSet {
  const WorkoutSet({
    this.id,
    required this.sessionExerciseId,
    required this.setNumber,
    this.weight,
    this.reps,
    required this.isCompleted,
    this.hadSupport = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int sessionExerciseId;
  final int setNumber;
  final double? weight;
  final int? reps;
  final bool isCompleted;
  final bool hadSupport;
  final String createdAt;
  final String updatedAt;

  double volumeFor(WeightMeasurementType type) {
    if (!isCompleted || weight == null || reps == null) return 0;
    return weight! * reps! * type.volumeMultiplier;
  }

  WorkoutSet copyWith({
    int? id,
    int? sessionExerciseId,
    int? setNumber,
    double? weight,
    bool clearWeight = false,
    int? reps,
    bool clearReps = false,
    bool? isCompleted,
    bool? hadSupport,
    String? createdAt,
    String? updatedAt,
  }) {
    return WorkoutSet(
      id: id ?? this.id,
      sessionExerciseId: sessionExerciseId ?? this.sessionExerciseId,
      setNumber: setNumber ?? this.setNumber,
      weight: clearWeight ? null : (weight ?? this.weight),
      reps: clearReps ? null : (reps ?? this.reps),
      isCompleted: isCompleted ?? this.isCompleted,
      hadSupport: hadSupport ?? this.hadSupport,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'session_exercise_id': sessionExerciseId,
    'set_number': setNumber,
    'weight': weight,
    'reps': reps,
    'is_completed': isCompleted ? 1 : 0,
    'had_support': hadSupport ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory WorkoutSet.fromMap(Map<String, Object?> map) {
    return WorkoutSet(
      id: map['id'] as int?,
      sessionExerciseId: map['session_exercise_id'] as int,
      setNumber: map['set_number'] as int,
      weight: (map['weight'] as num?)?.toDouble(),
      reps: map['reps'] as int?,
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      hadSupport: (map['had_support'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class DropSetEntry {
  const DropSetEntry({
    this.id,
    required this.sessionExerciseId,
    required this.stageNumber,
    this.weight,
    this.reps,
    required this.isCompleted,
    this.hadSupport = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final int sessionExerciseId;
  final int stageNumber;
  final double? weight;
  final int? reps;
  final bool isCompleted;
  final bool hadSupport;
  final String createdAt;
  final String updatedAt;

  double volumeFor(WeightMeasurementType type) {
    if (!isCompleted || weight == null || reps == null) return 0;
    return weight! * reps! * type.volumeMultiplier;
  }

  DropSetEntry copyWith({
    int? id,
    int? sessionExerciseId,
    int? stageNumber,
    double? weight,
    int? reps,
    bool? isCompleted,
    bool? hadSupport,
    String? createdAt,
    String? updatedAt,
  }) {
    return DropSetEntry(
      id: id ?? this.id,
      sessionExerciseId: sessionExerciseId ?? this.sessionExerciseId,
      stageNumber: stageNumber ?? this.stageNumber,
      weight: weight ?? this.weight,
      reps: reps ?? this.reps,
      isCompleted: isCompleted ?? this.isCompleted,
      hadSupport: hadSupport ?? this.hadSupport,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'session_exercise_id': sessionExerciseId,
    'stage_number': stageNumber,
    'weight': weight,
    'reps': reps,
    'is_completed': isCompleted ? 1 : 0,
    'had_support': hadSupport ? 1 : 0,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory DropSetEntry.fromMap(Map<String, Object?> map) {
    return DropSetEntry(
      id: map['id'] as int?,
      sessionExerciseId: map['session_exercise_id'] as int,
      stageNumber: map['stage_number'] as int,
      weight: (map['weight'] as num?)?.toDouble(),
      reps: map['reps'] as int?,
      isCompleted: (map['is_completed'] as int? ?? 0) == 1,
      hadSupport: (map['had_support'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class SessionExercise {
  const SessionExercise({
    this.id,
    required this.sessionId,
    required this.exerciseId,
    required this.sortOrder,
    required this.prescribedSets,
    required this.repRangeMin,
    required this.repRangeMax,
    required this.restReference,
    required this.weightType,
    required this.createdAt,
    required this.updatedAt,
    this.exercise,
    this.sets = const [],
    this.dropSets = const [],
  });

  final int? id;
  final int sessionId;
  final int exerciseId;
  final int sortOrder;
  final int prescribedSets;
  final int repRangeMin;
  final int repRangeMax;
  final String restReference;
  final WeightMeasurementType weightType;
  final String createdAt;
  final String updatedAt;
  final Exercise? exercise;
  final List<WorkoutSet> sets;
  final List<DropSetEntry> dropSets;

  int get completedSetsCount => sets.where((s) => s.isCompleted).length;
  int get completedDropSetsCount => dropSets.where((d) => d.isCompleted).length;
  bool get isExerciseCompleted =>
      sets.isNotEmpty && completedSetsCount >= prescribedSets;

  double get totalVolume =>
      sets.fold<double>(0, (sum, s) => sum + s.volumeFor(weightType));

  double get totalDropSetVolume =>
      dropSets.fold<double>(0, (sum, d) => sum + d.volumeFor(weightType));

  int get totalReps => sets
      .where((s) => s.isCompleted && s.reps != null)
      .fold<int>(0, (sum, s) => sum + s.reps!);

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'session_id': sessionId,
    'exercise_id': exerciseId,
    'sort_order': sortOrder,
    'prescribed_sets': prescribedSets,
    'rep_range_min': repRangeMin,
    'rep_range_max': repRangeMax,
    'rest_reference': restReference,
    'weight_type': weightType.dbValue,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory SessionExercise.fromMap(
    Map<String, Object?> map, {
    Exercise? exercise,
    List<WorkoutSet> sets = const [],
    List<DropSetEntry> dropSets = const [],
  }) {
    return SessionExercise(
      id: map['id'] as int?,
      sessionId: map['session_id'] as int,
      exerciseId: map['exercise_id'] as int,
      sortOrder: map['sort_order'] as int,
      prescribedSets: map['prescribed_sets'] as int,
      repRangeMin: map['rep_range_min'] as int,
      repRangeMax: map['rep_range_max'] as int,
      restReference: map['rest_reference'] as String? ?? '',
      weightType: WeightMeasurementType.fromDbValue(
        map['weight_type'] as String,
      ),
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
      exercise: exercise,
      sets: sets,
      dropSets: dropSets,
    );
  }
}

class WorkoutSession {
  const WorkoutSession({
    this.id,
    required this.templateId,
    required this.workoutDate,
    required this.status,
    required this.startedAt,
    this.completedAt,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
    this.template,
    this.exercises = const [],
  });

  final int? id;
  final int templateId;
  final String workoutDate; // YYYY-MM-DD
  final SessionStatus status;
  final String startedAt;
  final String? completedAt;
  final String notes;
  final String createdAt;
  final String updatedAt;
  final WorkoutTemplate? template;
  final List<SessionExercise> exercises;

  int get totalPrescribedSets =>
      exercises.fold<int>(0, (sum, e) => sum + e.prescribedSets);

  int get totalCompletedSets =>
      exercises.fold<int>(0, (sum, e) => sum + e.completedSetsCount);

  int get totalCompletedDropSets =>
      exercises.fold<int>(0, (sum, e) => sum + e.completedDropSetsCount);

  int get completedExercisesCount =>
      exercises.where((e) => e.isExerciseCompleted).length;

  int get totalReps => exercises.fold<int>(0, (sum, e) => sum + e.totalReps);

  double get totalVolume =>
      exercises.fold<double>(0, (sum, e) => sum + e.totalVolume);

  double get completionRatio {
    final total = totalPrescribedSets;
    if (total == 0) return 0;
    return (totalCompletedSets / total).clamp(0.0, 1.0);
  }

  Map<String, Object?> toMap() => {
    if (id != null) 'id': id,
    'template_id': templateId,
    'workout_date': workoutDate,
    'status': status.dbValue,
    'started_at': startedAt,
    'completed_at': completedAt,
    'notes': notes,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory WorkoutSession.fromMap(
    Map<String, Object?> map, {
    WorkoutTemplate? template,
    List<SessionExercise> exercises = const [],
  }) {
    return WorkoutSession(
      id: map['id'] as int?,
      templateId: map['template_id'] as int,
      workoutDate: map['workout_date'] as String,
      status: SessionStatus.fromDbValue(map['status'] as String),
      startedAt: map['started_at'] as String,
      completedAt: map['completed_at'] as String?,
      notes: map['notes'] as String? ?? '',
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
      template: template,
      exercises: exercises,
    );
  }
}
