import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/database_helper.dart';
import '../models/enums.dart';
import '../models/exercise.dart';
import '../models/workout_session.dart';
import 'workout_repository.dart';

class ExerciseSessionPoint {
  const ExerciseSessionPoint({
    required this.sessionId,
    required this.date,
    required this.weightType,
    required this.maxWeight,
    required this.bestReps,
    required this.totalReps,
    required this.volume,
    required this.sets,
    required this.dropSets,
  });

  final int sessionId;
  final String date;
  final WeightMeasurementType weightType;
  final double maxWeight;
  final int bestReps;
  final int totalReps;
  final double volume;
  final List<WorkoutSet> sets;
  final List<DropSetEntry> dropSets;
}

class OverloadFeedback {
  const OverloadFeedback({
    required this.status,
    required this.summary,
    this.shouldSuggestWeightIncrease = false,
    this.suggestionText,
  });

  final OverloadStatus status;
  final String summary;
  final bool shouldSuggestWeightIncrease;
  final String? suggestionText;
}

class OverallStats {
  const OverallStats({
    required this.totalWorkouts,
    required this.completedWorkouts,
    required this.partialWorkouts,
    required this.completedWorkingSets,
    required this.totalRepetitions,
    required this.completedDropSets,
    required this.totalVolume,
    required this.personalRecordsCount,
    required this.weeklyCompletionRate,
    required this.consistencyPercent,
    required this.muscleGroupSets,
    required this.weeklyConsistencyBuckets,
    required this.weeklySetBuckets,
    required this.weeklyVolumeBuckets,
    required this.groupedMuscleSets,
    required this.prevWorkouts,
    required this.prevWorkingSets,
    required this.prevVolume,
    required this.prevPersonalRecordsCount,
  });

  final int totalWorkouts;
  final int completedWorkouts;
  final int partialWorkouts;
  final int completedWorkingSets;
  final int totalRepetitions;
  final int completedDropSets;
  final double totalVolume;
  final int personalRecordsCount;
  final double weeklyCompletionRate;
  final double consistencyPercent;
  final Map<String, int> muscleGroupSets;
  final List<WeeklyBucket> weeklyConsistencyBuckets;
  final List<WeeklyBucket> weeklySetBuckets;
  final List<WeeklyBucket> weeklyVolumeBuckets;
  final Map<String, int> groupedMuscleSets;
  final int prevWorkouts;
  final int prevWorkingSets;
  final double prevVolume;
  final int prevPersonalRecordsCount;
}

class WeeklyBucket {
  const WeeklyBucket({required this.label, required this.value});

  final String label;
  final double value;
}

class WeeklyReportData {
  const WeeklyReportData({
    required this.weekStart,
    required this.weekEnd,
    required this.completedWorkouts,
    required this.completedSets,
    required this.pushCompleted,
    required this.pullCompleted,
    required this.legsCompleted,
    required this.totalReps,
    required this.totalDropSets,
    required this.totalVolume,
    required this.personalRecords,
    required this.improvedExercises,
    required this.prevWeekWorkouts,
    required this.prevWeekSets,
    required this.prevWeekVolume,
    required this.sessionsByWeekday,
  });

  final DateTime weekStart;
  final DateTime weekEnd;
  final int completedWorkouts;
  final int completedSets;
  final int pushCompleted;
  final int pullCompleted;
  final int legsCompleted;
  final int totalReps;
  final int totalDropSets;
  final double totalVolume;
  final List<String> personalRecords;
  final List<String> improvedExercises;
  final int prevWeekWorkouts;
  final int prevWeekSets;
  final double prevWeekVolume;
  final Map<int, WorkoutSession?> sessionsByWeekday;
}

class MonthlyReportData {
  const MonthlyReportData({
    required this.monthStart,
    required this.totalWorkouts,
    required this.consistencyPercent,
    required this.totalWorkingSets,
    required this.totalReps,
    required this.totalDropSets,
    required this.totalVolume,
    required this.personalRecords,
    required this.improvedExercises,
    required this.muscleGroupSets,
    required this.weeklyWorkouts,
  });

  final DateTime monthStart;
  final int totalWorkouts;
  final double consistencyPercent;
  final int totalWorkingSets;
  final int totalReps;
  final int totalDropSets;
  final double totalVolume;
  final List<String> personalRecords;
  final List<String> improvedExercises;
  final Map<String, int> muscleGroupSets;
  final List<WeeklyBucket> weeklyWorkouts;
}

class AnalyticsRepository {
  AnalyticsRepository(this._dbHelper, this._workoutRepo);

  final DatabaseHelper _dbHelper;
  final WorkoutRepository _workoutRepo;

  static String formatYmd(DateTime date) =>
      DateFormat('yyyy-MM-dd').format(date);

  static DateTime startOfWeek(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);
    return normalized.subtract(Duration(days: normalized.weekday - 1));
  }

  (String?, String?) dateBoundsForFilter(
    DateRangeFilter filter, {
    DateTime? now,
    DateTimeRange? customRange,
  }) {
    final today = now ?? DateTime.now();
    final todayOnly = DateTime(today.year, today.month, today.day);
    switch (filter) {
      case DateRangeFilter.thisWeek:
        final start = startOfWeek(todayOnly);
        final end = start.add(const Duration(days: 6));
        return (formatYmd(start), formatYmd(end));
      case DateRangeFilter.lastWeek:
        final start = startOfWeek(todayOnly).subtract(const Duration(days: 7));
        final end = start.add(const Duration(days: 6));
        return (formatYmd(start), formatYmd(end));
      case DateRangeFilter.last4Weeks:
        final start = todayOnly.subtract(const Duration(days: 27));
        return (formatYmd(start), formatYmd(todayOnly));
      case DateRangeFilter.thisMonth:
        final start = DateTime(todayOnly.year, todayOnly.month, 1);
        final end = DateTime(todayOnly.year, todayOnly.month + 1, 0);
        return (formatYmd(start), formatYmd(end));
      case DateRangeFilter.lastMonth:
        final start = DateTime(todayOnly.year, todayOnly.month - 1, 1);
        final end = DateTime(todayOnly.year, todayOnly.month, 0);
        return (formatYmd(start), formatYmd(end));
      case DateRangeFilter.allTime:
        return (null, null);
      case DateRangeFilter.custom:
        if (customRange == null) return (null, null);
        return (formatYmd(customRange.start), formatYmd(customRange.end));
    }
  }

  static String _donutBucketForMuscle(String primaryMuscle) {
    switch (primaryMuscle) {
      case 'Chest':
        return 'Chest';
      case 'Back/Lats':
        return 'Back/Lats';
      case 'Quads':
      case 'Hamstrings':
      case 'Calves':
      case 'Glutes':
        return 'Legs';
      case 'Shoulders':
      case 'Side Delts':
      case 'Rear Delts':
      case 'Front Delts':
        return 'Shoulders';
      case 'Biceps':
      case 'Triceps':
      case 'Forearms':
      case 'Brachialis':
        return 'Arms';
      default:
        return 'Legs';
    }
  }

  Future<OverallStats> getOverallStats(
    DateRangeFilter filter, {
    DateTime? now,
    DateTimeRange? customRange,
  }) async {
    final (start, end) = dateBoundsForFilter(
      filter,
      now: now,
      customRange: customRange,
    );
    final sessions = await _workoutRepo.getAllSessions(
      startDate: start,
      endDate: end,
    );

    final finished = sessions
        .where((s) => s.status != SessionStatus.inProgress)
        .toList();

    int completedWorkouts = 0;
    int partialWorkouts = 0;
    int completedWorkingSets = 0;
    int totalReps = 0;
    int completedDropSets = 0;
    double totalVolume = 0;
    final muscleSets = <String, int>{};
    final groupedMuscles = <String, int>{};

    for (final session in finished) {
      if (session.status == SessionStatus.completed) {
        completedWorkouts++;
      } else if (session.status == SessionStatus.partial) {
        partialWorkouts++;
      }
      completedWorkingSets += session.totalCompletedSets;
      totalReps += session.totalReps;
      completedDropSets += session.totalCompletedDropSets;
      totalVolume += session.totalVolume;

      for (final se in session.exercises) {
        final primary = se.exercise?.primaryMuscle ?? 'Other';
        final count = se.completedSetsCount;
        if (count > 0) {
          muscleSets[primary] = (muscleSets[primary] ?? 0) + count;
          final bucket = _donutBucketForMuscle(primary);
          groupedMuscles[bucket] = (groupedMuscles[bucket] ?? 0) + count;
        }
      }
    }

    // Personal records across all exercises in range
    final prCount = await _countPersonalRecordsInRange(sessions);

    // Previous equivalent period for comparison
    int prevWorkouts = 0;
    int prevWorkingSets = 0;
    double prevVolume = 0;
    int prevPrCount = 0;
    if (start != null && end != null) {
      final startDt = DateTime.parse(start);
      final endDt = DateTime.parse(end);
      final spanDays = endDt.difference(startDt).inDays + 1;
      final prevEnd = startDt.subtract(const Duration(days: 1));
      final prevStart = prevEnd.subtract(Duration(days: spanDays - 1));
      final prevSessions = await _workoutRepo.getAllSessions(
        startDate: formatYmd(prevStart),
        endDate: formatYmd(prevEnd),
      );
      final prevFinished = prevSessions
          .where((s) => s.status != SessionStatus.inProgress)
          .toList();
      prevWorkouts = prevFinished.length;
      prevWorkingSets = prevFinished.fold<int>(
        0,
        (sum, s) => sum + s.totalCompletedSets,
      );
      prevVolume = prevFinished.fold<double>(
        0,
        (sum, s) => sum + s.totalVolume,
      );
      prevPrCount = await _countPersonalRecordsInRange(prevSessions);
    }

    // Consistency & weekly completion rate
    final today = now ?? DateTime.now();
    final weekStart = startOfWeek(today);
    final weekEnd = weekStart.add(const Duration(days: 6));
    final thisWeekSessions = await _workoutRepo.getAllSessions(
      startDate: formatYmd(weekStart),
      endDate: formatYmd(weekEnd),
    );
    final thisWeekFinished = thisWeekSessions
        .where((s) => s.status != SessionStatus.inProgress)
        .length;
    final weeklyCompletionRate = (thisWeekFinished / 6.0).clamp(0.0, 1.0);

    final weeksSpan = _estimateWeeksInRange(filter, finished, customRange);
    final expectedWorkouts = weeksSpan * 6;
    final consistency = expectedWorkouts > 0
        ? (finished.length / expectedWorkouts * 100).clamp(0.0, 100.0)
        : 0.0;

    // Weekly buckets (last 4 weeks for W1..W4 / 6 weeks)
    final allSessions = await _workoutRepo.getAllSessions();
    final consistencyBuckets = <WeeklyBucket>[];
    final setBuckets = <WeeklyBucket>[];
    final volumeBuckets = <WeeklyBucket>[];
    for (int i = 3; i >= 0; i--) {
      final ws = weekStart.subtract(Duration(days: i * 7));
      final we = ws.add(const Duration(days: 6));
      final wsStr = formatYmd(ws);
      final weStr = formatYmd(we);
      final inWeek = allSessions.where(
        (s) =>
            s.status != SessionStatus.inProgress &&
            s.workoutDate.compareTo(wsStr) >= 0 &&
            s.workoutDate.compareTo(weStr) <= 0,
      );
      final label = 'W${4 - i}';
      consistencyBuckets.add(
        WeeklyBucket(label: label, value: inWeek.length.toDouble()),
      );
      final setsSum = inWeek.fold<int>(
        0,
        (sum, s) => sum + s.totalCompletedSets,
      );
      final volSum = inWeek.fold<double>(0, (sum, s) => sum + s.totalVolume);
      setBuckets.add(WeeklyBucket(label: label, value: setsSum.toDouble()));
      volumeBuckets.add(WeeklyBucket(label: label, value: volSum));
    }

    return OverallStats(
      totalWorkouts: finished.length,
      completedWorkouts: completedWorkouts,
      partialWorkouts: partialWorkouts,
      completedWorkingSets: completedWorkingSets,
      totalRepetitions: totalReps,
      completedDropSets: completedDropSets,
      totalVolume: totalVolume,
      personalRecordsCount: prCount,
      weeklyCompletionRate: weeklyCompletionRate,
      consistencyPercent: consistency,
      muscleGroupSets: muscleSets,
      weeklyConsistencyBuckets: consistencyBuckets,
      weeklySetBuckets: setBuckets,
      weeklyVolumeBuckets: volumeBuckets,
      groupedMuscleSets: groupedMuscles,
      prevWorkouts: prevWorkouts,
      prevWorkingSets: prevWorkingSets,
      prevVolume: prevVolume,
      prevPersonalRecordsCount: prevPrCount,
    );
  }

  int _estimateWeeksInRange(
    DateRangeFilter filter,
    List<WorkoutSession> finished,
    DateTimeRange? customRange,
  ) {
    switch (filter) {
      case DateRangeFilter.thisWeek:
      case DateRangeFilter.lastWeek:
        return 1;
      case DateRangeFilter.last4Weeks:
      case DateRangeFilter.thisMonth:
      case DateRangeFilter.lastMonth:
        return 4;
      case DateRangeFilter.custom:
        if (customRange == null) return 1;
        return ((customRange.duration.inDays + 1) / 7).ceil().clamp(1, 520);
      case DateRangeFilter.allTime:
        if (finished.isEmpty) return 1;
        final dates =
            finished.map((s) => DateTime.parse(s.workoutDate)).toList()..sort();
        final days = dates.last.difference(dates.first).inDays + 1;
        return (days / 7).ceil().clamp(1, 520);
    }
  }

  Future<int> _countPersonalRecordsInRange(
    List<WorkoutSession> sessionsInRange,
  ) async {
    final db = await _dbHelper.database;
    final allPrRows = await db.rawQuery('''
      SELECT se.exercise_id, se.weight_type, MAX(wset.weight) AS max_w, ws.workout_date
      FROM workout_sets wset
      INNER JOIN session_exercises se ON se.id = wset.session_exercise_id
      INNER JOIN workout_sessions ws ON ws.id = se.session_id
      WHERE wset.is_completed = 1 AND wset.weight IS NOT NULL
      GROUP BY se.exercise_id, se.weight_type
    ''');

    final inRangeIds = sessionsInRange
        .map((s) => s.id)
        .whereType<int>()
        .toSet();
    if (inRangeIds.isEmpty) return 0;

    int count = 0;
    for (final row in allPrRows) {
      final exId = row['exercise_id'] as int;
      final wt = row['weight_type'] as String;
      final maxW = (row['max_w'] as num?)?.toDouble();
      if (maxW == null) continue;

      for (final s in sessionsInRange) {
        if (s.status == SessionStatus.inProgress) continue;
        final hit = s.exercises.any(
          (se) =>
              se.exerciseId == exId &&
              se.weightType.dbValue == wt &&
              se.sets.any(
                (st) =>
                    st.isCompleted && st.weight != null && st.weight! >= maxW,
              ),
        );
        if (hit) {
          count++;
          break;
        }
      }
    }
    return count;
  }

  Future<List<ExerciseSessionPoint>> getExerciseHistory(
    int exerciseId, {
    DateRangeFilter filter = DateRangeFilter.allTime,
    DateTime? now,
  }) async {
    final (start, end) = dateBoundsForFilter(filter, now: now);
    final sessions = await _workoutRepo.getAllSessions(
      startDate: start,
      endDate: end,
    );

    final points = <ExerciseSessionPoint>[];
    for (final session in sessions.reversed) {
      for (final se in session.exercises) {
        if (se.exerciseId != exerciseId) continue;
        final completedSets = se.sets
            .where((s) => s.isCompleted && s.weight != null && s.reps != null)
            .toList();
        if (completedSets.isEmpty) continue;

        double maxW = 0;
        int bestR = 0;
        for (final s in completedSets) {
          if (s.weight! > maxW) maxW = s.weight!;
          if (s.reps! > bestR) bestR = s.reps!;
        }

        points.add(
          ExerciseSessionPoint(
            sessionId: session.id!,
            date: session.workoutDate,
            weightType: se.weightType,
            maxWeight: maxW,
            bestReps: bestR,
            totalReps: se.totalReps,
            volume: se.totalVolume,
            sets: completedSets,
            dropSets: se.dropSets.where((d) => d.isCompleted).toList(),
          ),
        );
      }
    }
    return points;
  }

  Future<OverloadFeedback> evaluateExerciseOverload(
    Exercise exercise,
    List<ExerciseSessionPoint> points, {
    int? targetRepMax,
  }) async {
    if (points.length < 2) {
      return const OverloadFeedback(
        status: OverloadStatus.insufficientData,
        summary: 'Log at least 2 sessions to track progression.',
      );
    }

    final latest = points.last;
    // Only compare against comparable weight measurement type.
    final comparable = points
        .where((p) => p.weightType == latest.weightType)
        .toList();
    if (comparable.length < 2) {
      return const OverloadFeedback(
        status: OverloadStatus.insufficientData,
        summary:
            'Not enough sessions with matching weight measurement type yet.',
      );
    }

    final prev = comparable[comparable.length - 2];
    final historicalMax = comparable
        .sublist(0, comparable.length - 1)
        .fold<double>(0, (m, p) => p.maxWeight > m ? p.maxWeight : m);

    // Check if upper rep range reached across all working sets at consistent weight.
    bool upperRangeReached = false;
    if (targetRepMax != null && latest.sets.isNotEmpty) {
      final firstW = latest.sets.first.weight;
      final sameWeight =
          firstW != null && latest.sets.every((s) => s.weight == firstW);
      final allAtTop = latest.sets.every((s) => (s.reps ?? 0) >= targetRepMax);
      upperRangeReached = sameWeight && allAtTop;
    }

    final suggestion = upperRangeReached
        ? 'All working sets hit $targetRepMax+ reps at consistent weight — consider a small weight increase next session.'
        : null;

    if (latest.maxWeight > historicalMax && historicalMax > 0) {
      return OverloadFeedback(
        status: OverloadStatus.newPr,
        summary:
            'New personal record: ${_fmt(latest.maxWeight)} kg (${latest.weightType.shortLabel}).',
        shouldSuggestWeightIncrease: upperRangeReached,
        suggestionText: suggestion,
      );
    }
    if (latest.maxWeight > prev.maxWeight) {
      return OverloadFeedback(
        status: OverloadStatus.weightIncreased,
        summary:
            'Weight increased from ${_fmt(prev.maxWeight)} to ${_fmt(latest.maxWeight)} kg.',
        shouldSuggestWeightIncrease: upperRangeReached,
        suggestionText: suggestion,
      );
    }
    if (latest.maxWeight == prev.maxWeight &&
        latest.totalReps > prev.totalReps) {
      return OverloadFeedback(
        status: OverloadStatus.repsIncreased,
        summary:
            'Reps increased from ${prev.totalReps} to ${latest.totalReps} at ${_fmt(latest.maxWeight)} kg.',
        shouldSuggestWeightIncrease: upperRangeReached,
        suggestionText: suggestion,
      );
    }
    if (latest.maxWeight == prev.maxWeight &&
        latest.totalReps == prev.totalReps) {
      return OverloadFeedback(
        status: OverloadStatus.maintained,
        summary: 'Performance maintained vs. previous comparable session.',
        shouldSuggestWeightIncrease: upperRangeReached,
        suggestionText: suggestion,
      );
    }
    return OverloadFeedback(
      status: OverloadStatus.decreased,
      summary:
          'Slightly below previous session (${_fmt(prev.maxWeight)} kg, ${prev.totalReps} reps).',
      shouldSuggestWeightIncrease: upperRangeReached,
      suggestionText: suggestion,
    );
  }

  Future<WeeklyReportData> getWeeklyReport(DateTime weekStart) async {
    final ws = DateTime(weekStart.year, weekStart.month, weekStart.day);
    final we = ws.add(const Duration(days: 6));
    final prevWs = ws.subtract(const Duration(days: 7));
    final prevWe = ws.subtract(const Duration(days: 1));

    final currentSessions = await _workoutRepo.getAllSessions(
      startDate: formatYmd(ws),
      endDate: formatYmd(we),
    );
    final prevSessions = await _workoutRepo.getAllSessions(
      startDate: formatYmd(prevWs),
      endDate: formatYmd(prevWe),
    );

    final finished = currentSessions
        .where((s) => s.status != SessionStatus.inProgress)
        .toList();
    final prevFinished = prevSessions
        .where((s) => s.status != SessionStatus.inProgress)
        .toList();

    int push = 0, pull = 0, legs = 0;
    int sets = 0, reps = 0, drops = 0;
    double volume = 0;

    final byWeekday = <int, WorkoutSession?>{
      for (int d = 1; d <= 7; d++) d: null,
    };
    for (final s in currentSessions) {
      final dt = DateTime.parse(s.workoutDate);
      byWeekday[dt.weekday] = s;
    }

    for (final s in finished) {
      switch (s.template?.category) {
        case WorkoutCategory.push:
          push++;
          break;
        case WorkoutCategory.pull:
          pull++;
          break;
        case WorkoutCategory.legs:
          legs++;
          break;
        case WorkoutCategory.rest:
        case null:
          break;
      }
      sets += s.totalCompletedSets;
      reps += s.totalReps;
      drops += s.totalCompletedDropSets;
      volume += s.totalVolume;
    }

    final prs = <String>[];
    final improved = <String>[];
    for (final s in finished) {
      for (final se in s.exercises) {
        final history = await getExerciseHistory(se.exerciseId);
        if (history.length >= 2 && se.exercise != null) {
          final fb = await evaluateExerciseOverload(
            se.exercise!,
            history,
            targetRepMax: se.repRangeMax,
          );
          if (fb.status == OverloadStatus.newPr &&
              !prs.contains(se.exercise!.name)) {
            prs.add(se.exercise!.name);
          }
          if ((fb.status == OverloadStatus.weightIncreased ||
                  fb.status == OverloadStatus.repsIncreased ||
                  fb.status == OverloadStatus.newPr) &&
              !improved.contains(se.exercise!.name)) {
            improved.add(se.exercise!.name);
          }
        }
      }
    }

    return WeeklyReportData(
      weekStart: ws,
      weekEnd: we,
      completedWorkouts: finished.length,
      completedSets: sets,
      pushCompleted: push,
      pullCompleted: pull,
      legsCompleted: legs,
      totalReps: reps,
      totalDropSets: drops,
      totalVolume: volume,
      personalRecords: prs,
      improvedExercises: improved,
      prevWeekWorkouts: prevFinished.length,
      prevWeekSets: prevFinished.fold<int>(
        0,
        (sum, s) => sum + s.totalCompletedSets,
      ),
      prevWeekVolume: prevFinished.fold<double>(
        0,
        (sum, s) => sum + s.totalVolume,
      ),
      sessionsByWeekday: byWeekday,
    );
  }

  Future<MonthlyReportData> getMonthlyReport(DateTime month) async {
    final start = DateTime(month.year, month.month, 1);
    final end = DateTime(month.year, month.month + 1, 0);
    final sessions = await _workoutRepo.getAllSessions(
      startDate: formatYmd(start),
      endDate: formatYmd(end),
    );
    final finished = sessions
        .where((s) => s.status != SessionStatus.inProgress)
        .toList();

    int sets = 0, reps = 0, drops = 0;
    double volume = 0;
    final muscleSets = <String, int>{};

    for (final s in finished) {
      sets += s.totalCompletedSets;
      reps += s.totalReps;
      drops += s.totalCompletedDropSets;
      volume += s.totalVolume;
      for (final se in s.exercises) {
        final primary = se.exercise?.primaryMuscle ?? 'Other';
        final c = se.completedSetsCount;
        if (c > 0) {
          muscleSets[primary] = (muscleSets[primary] ?? 0) + c;
        }
      }
    }

    // Count scheduled workout days (Mon-Sat) in the month
    int scheduledDays = 0;
    for (int d = 1; d <= end.day; d++) {
      final dt = DateTime(month.year, month.month, d);
      if (dt.weekday != DateTime.sunday) scheduledDays++;
    }
    final consistency = scheduledDays > 0
        ? (finished.length / scheduledDays * 100).clamp(0.0, 100.0)
        : 0.0;

    final weeklyWorkouts = <WeeklyBucket>[];
    for (int w = 0; w < 5; w++) {
      final wsDay = 1 + w * 7;
      if (wsDay > end.day) break;
      final weDay = (wsDay + 6).clamp(1, end.day);
      final wsStr = formatYmd(DateTime(month.year, month.month, wsDay));
      final weStr = formatYmd(DateTime(month.year, month.month, weDay));
      final cnt = finished
          .where(
            (s) =>
                s.workoutDate.compareTo(wsStr) >= 0 &&
                s.workoutDate.compareTo(weStr) <= 0,
          )
          .length;
      weeklyWorkouts.add(
        WeeklyBucket(label: 'W${w + 1}', value: cnt.toDouble()),
      );
    }

    final prs = <String>[];
    final improved = <String>[];
    final seenExerciseIds = <int>{};
    for (final s in finished) {
      for (final se in s.exercises) {
        if (!seenExerciseIds.add(se.exerciseId) || se.exercise == null) {
          continue;
        }
        final history = await getExerciseHistory(se.exerciseId);
        if (history.length >= 2) {
          final fb = await evaluateExerciseOverload(
            se.exercise!,
            history,
            targetRepMax: se.repRangeMax,
          );
          if (fb.status == OverloadStatus.newPr) prs.add(se.exercise!.name);
          if (fb.status == OverloadStatus.weightIncreased ||
              fb.status == OverloadStatus.repsIncreased ||
              fb.status == OverloadStatus.newPr) {
            improved.add(se.exercise!.name);
          }
        }
      }
    }

    return MonthlyReportData(
      monthStart: start,
      totalWorkouts: finished.length,
      consistencyPercent: consistency,
      totalWorkingSets: sets,
      totalReps: reps,
      totalDropSets: drops,
      totalVolume: volume,
      personalRecords: prs,
      improvedExercises: improved,
      muscleGroupSets: muscleSets,
      weeklyWorkouts: weeklyWorkouts,
    );
  }

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();
}
