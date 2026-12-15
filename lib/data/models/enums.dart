enum WorkoutCategory {
  push('push', 'Push'),
  pull('pull', 'Pull'),
  legs('legs', 'Legs'),
  rest('rest', 'Rest');

  const WorkoutCategory(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static WorkoutCategory fromDbValue(String value) {
    return WorkoutCategory.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WorkoutCategory.rest,
    );
  }
}

enum WeightMeasurementType {
  perDumbbell('per_dumbbell', 'Per Dumbbell', 'kg / DB', 2.0),
  perBarbellSide('per_barbell_side', 'Per Barbell Side', 'kg / side', 2.0),
  totalBarbell('total_barbell', 'Total Barbell', 'kg total', 1.0),
  machineWeight('machine_weight', 'Machine Weight', 'kg stack', 1.0),
  bodyweightOrAdded(
    'bodyweight_or_added',
    'Bodyweight / Added',
    'kg added',
    1.0,
  );

  const WeightMeasurementType(
    this.dbValue,
    this.label,
    this.shortLabel,
    this.volumeMultiplier,
  );

  final String dbValue;
  final String label;
  final String shortLabel;
  final double volumeMultiplier;

  static WeightMeasurementType fromDbValue(String value) {
    return WeightMeasurementType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => WeightMeasurementType.machineWeight,
    );
  }
}

enum SessionStatus {
  inProgress('in_progress', 'In Progress'),
  completed('completed', 'Completed'),
  partial('partial', 'Partially Completed');

  const SessionStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static SessionStatus fromDbValue(String value) {
    return SessionStatus.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => SessionStatus.inProgress,
    );
  }
}

enum OverloadStatus {
  weightIncreased('Weight increased'),
  repsIncreased('Reps increased'),
  maintained('Performance maintained'),
  decreased('Performance decreased'),
  newPr('New personal record'),
  insufficientData('Insufficient data');

  const OverloadStatus(this.label);
  final String label;
}

enum DateRangeFilter {
  thisWeek('This Week'),
  lastWeek('Last Week'),
  last4Weeks('Last 4 Weeks'),
  thisMonth('This Month'),
  lastMonth('Last Month'),
  allTime('All Time'),
  custom('Custom Range');

  const DateRangeFilter(this.label);
  final String label;
}
