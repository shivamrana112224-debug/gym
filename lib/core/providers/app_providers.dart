import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/enums.dart';
import '../../data/models/exercise.dart';
import '../../data/models/nutrition_models.dart';
import '../../data/models/workout_session.dart';
import '../../data/models/workout_template.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/backup_repository.dart';
import '../../data/repositories/body_progress_repository.dart';
import '../../data/repositories/export_repository.dart';
import '../../data/repositories/nutrition_repository.dart';
import '../../data/repositories/physique_repository.dart';
import '../../data/repositories/plan_repository.dart';
import '../../data/repositories/workout_repository.dart';
import '../../data/models/physique_models.dart';
import '../../data/models/workout_plan_models.dart';
import '../database/database_helper.dart';

final databaseHelperProvider = Provider<DatabaseHelper>((ref) {
  final helper = DatabaseHelper();
  ref.onDispose(() => helper.close());
  return helper;
});

final workoutRepositoryProvider = Provider<WorkoutRepository>((ref) {
  return WorkoutRepository(ref.watch(databaseHelperProvider));
});

final analyticsRepositoryProvider = Provider<AnalyticsRepository>((ref) {
  return AnalyticsRepository(
    ref.watch(databaseHelperProvider),
    ref.watch(workoutRepositoryProvider),
  );
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(
    ref.watch(databaseHelperProvider),
    ref.watch(workoutRepositoryProvider),
  );
});

/// Selected bottom navigation tab index (0=Today, 1=History, 2=Progress, 3=Plan)
final bottomTabIndexProvider = StateProvider<int>((ref) => 0);

/// Selected weekday on Today Dashboard (defaults to local current weekday 1..7)
final selectedWeekdayProvider = StateProvider<int>((ref) {
  return DateTime.now().weekday;
});

/// Bumped whenever any workout session/set/drop-set mutates so dependent providers refresh.
final workoutDataVersionProvider = StateProvider<int>((ref) => 0);

final hapticsEnabledProvider = FutureProvider<bool>((ref) async {
  ref.watch(workoutDataVersionProvider);
  final repo = ref.watch(workoutRepositoryProvider);
  final val = await repo.getSetting('haptics_enabled');
  return val != 'false';
});

final allExercisesProvider = FutureProvider<List<Exercise>>((ref) async {
  return ref.watch(workoutRepositoryProvider).getAllExercises();
});

final allTemplatesProvider = FutureProvider<List<WorkoutTemplate>>((ref) async {
  return ref.watch(workoutRepositoryProvider).getAllTemplates();
});

final templateExercisesProvider =
    FutureProvider.family<List<WorkoutTemplateExercise>, int>((
      ref,
      templateId,
    ) async {
      return ref
          .watch(workoutRepositoryProvider)
          .getTemplateExercises(templateId);
    });

/// Only returns an active unfinished session if at least 1 set or drop-set was logged.
final activeInProgressSessionProvider = FutureProvider<WorkoutSession?>((
  ref,
) async {
  ref.watch(workoutDataVersionProvider);
  final active = await ref
      .watch(workoutRepositoryProvider)
      .getActiveInProgressSession();
  if (active == null) return null;
  if (active.totalCompletedSets == 0 && active.totalCompletedDropSets == 0) {
    return null;
  }
  return active;
});

final allSessionsProvider = FutureProvider<List<WorkoutSession>>((ref) async {
  ref.watch(workoutDataVersionProvider);
  return ref.watch(workoutRepositoryProvider).getAllSessions();
});

final sessionByIdProvider = FutureProvider.family<WorkoutSession?, int>((
  ref,
  sessionId,
) async {
  ref.watch(workoutDataVersionProvider);
  return ref.watch(workoutRepositoryProvider).getSessionById(sessionId);
});

final progressDateFilterProvider = StateProvider<DateRangeFilter>(
  (ref) => DateRangeFilter.last4Weeks,
);

final customDateRangeProvider = StateProvider<DateTimeRange?>((ref) => null);

final overallStatsProvider = FutureProvider<OverallStats>((ref) async {
  ref.watch(workoutDataVersionProvider);
  final filter = ref.watch(progressDateFilterProvider);
  final customRange = ref.watch(customDateRangeProvider);
  return ref
      .watch(analyticsRepositoryProvider)
      .getOverallStats(filter, customRange: customRange);
});

final physiqueRepositoryProvider = Provider<PhysiqueRepository>((ref) {
  return PhysiqueRepository(ref.watch(databaseHelperProvider));
});

final physiqueDataVersionProvider = StateProvider<int>((ref) => 0);

final physiqueEntriesProvider = FutureProvider<List<PhysiqueEntry>>((
  ref,
) async {
  ref.watch(physiqueDataVersionProvider);
  return ref.watch(physiqueRepositoryProvider).getAllEntries();
});

final physiqueBiometricLockProvider = FutureProvider<bool>((ref) async {
  ref.watch(physiqueDataVersionProvider);
  final val = await ref
      .watch(databaseHelperProvider)
      .getSetting('physique_biometric_lock');
  return val == 'true';
});

final physiquePrivacyModeProvider = FutureProvider<bool>((ref) async {
  ref.watch(physiqueDataVersionProvider);
  final val = await ref
      .watch(databaseHelperProvider)
      .getSetting('physique_privacy_mode');
  return val == 'true';
});

final physiqueSessionUnlockedProvider = StateProvider<bool>((ref) => false);

final storageUsageProvider = FutureProvider<StorageUsageInfo>((ref) async {
  ref.watch(workoutDataVersionProvider);
  ref.watch(physiqueDataVersionProvider);
  return ref.watch(physiqueRepositoryProvider).getStorageUsage();
});

final planRepositoryProvider = Provider<PlanRepository>((ref) {
  return PlanRepository(ref.watch(databaseHelperProvider));
});

final planDataVersionProvider = StateProvider<int>((ref) => 0);

final allPlansProvider = FutureProvider<List<WorkoutPlan>>((ref) async {
  ref.watch(planDataVersionProvider);
  ref.watch(workoutDataVersionProvider);
  return ref.watch(planRepositoryProvider).getAllPlans();
});

final activePlanProvider = FutureProvider<WorkoutPlan?>((ref) async {
  ref.watch(planDataVersionProvider);
  ref.watch(workoutDataVersionProvider);
  return ref.watch(planRepositoryProvider).getActivePlan();
});

final nutritionRepositoryProvider = Provider<NutritionRepository>((ref) {
  return NutritionRepository(ref.watch(databaseHelperProvider));
});

final nutritionDataVersionProvider = StateProvider<int>((ref) => 0);

final nutritionSelectedDateProvider = StateProvider<String>(
  (ref) => DateFormat('yyyy-MM-dd').format(DateTime.now()),
);

final dailyNutritionSummaryProvider = FutureProvider<DailyNutritionSummary>((
  ref,
) async {
  ref.watch(nutritionDataVersionProvider);
  final date = ref.watch(nutritionSelectedDateProvider);
  return ref.watch(nutritionRepositoryProvider).getDailySummary(date);
});

final nutritionPeriodStatsProvider =
    FutureProvider.family<NutritionPeriodStats, (String, String)>((
      ref,
      range,
    ) async {
      ref.watch(nutritionDataVersionProvider);
      final start = DateTime.parse(range.$1);
      final end = DateTime.parse(range.$2);
      return ref.watch(nutritionRepositoryProvider).getPeriodStats(start, end);
    });

final savedMealsProvider = FutureProvider<List<SavedMeal>>((ref) async {
  ref.watch(nutritionDataVersionProvider);
  return ref.watch(nutritionRepositoryProvider).getSavedMeals();
});

final dietPlansProvider = FutureProvider<List<DietPlan>>((ref) async {
  ref.watch(nutritionDataVersionProvider);
  return ref.watch(nutritionRepositoryProvider).getDietPlans();
});

final supplementsProvider = FutureProvider<List<Supplement>>((ref) async {
  ref.watch(nutritionDataVersionProvider);
  return ref.watch(nutritionRepositoryProvider).getSupplements();
});

final bodyProgressRepositoryProvider = Provider<BodyProgressRepository>((ref) {
  return BodyProgressRepository(ref.watch(databaseHelperProvider));
});

final bodyDataVersionProvider = StateProvider<int>((ref) => 0);

final bodyWeightLogsProvider = FutureProvider<List<BodyWeightLog>>((ref) async {
  ref.watch(bodyDataVersionProvider);
  return ref.watch(bodyProgressRepositoryProvider).getAllWeightLogs();
});

final bodyMeasurementLogsProvider = FutureProvider<List<BodyMeasurementLog>>((
  ref,
) async {
  ref.watch(bodyDataVersionProvider);
  return ref.watch(bodyProgressRepositoryProvider).getAllMeasurementLogs();
});

final bodyMeasurementRecordsProvider =
    FutureProvider<List<BodyMeasurementRecord>>((ref) async {
      ref.watch(bodyDataVersionProvider);
      return ref
          .watch(bodyProgressRepositoryProvider)
          .getAllMeasurementRecords();
    });

final bodySettingsProvider = FutureProvider<Map<String, String>>((ref) async {
  ref.watch(bodyDataVersionProvider);
  return ref.watch(bodyProgressRepositoryProvider).getBodySettings();
});

final bodySubTabIndexProvider = StateProvider<int>((ref) => 0);

final userNameProvider = FutureProvider<String>((ref) async {
  ref.watch(bodyDataVersionProvider);
  final raw = await ref.watch(databaseHelperProvider).getSetting('user_name');
  if (raw != null && raw.trim().isNotEmpty) return raw.trim();
  return 'Shivam';
});

final targetWeightKgProvider = FutureProvider<double?>((ref) async {
  ref.watch(bodyDataVersionProvider);
  final raw = await ref
      .watch(databaseHelperProvider)
      .getSetting('target_weight_kg');
  return raw != null ? double.tryParse(raw) : null;
});

final exportRepositoryProvider = Provider<ExportRepository>((ref) {
  return ExportRepository(ref.watch(databaseHelperProvider));
});
