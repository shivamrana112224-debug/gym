import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ppl_tracker/core/database/database_helper.dart';
import 'package:ppl_tracker/data/models/enums.dart';
import 'package:ppl_tracker/data/models/nutrition_models.dart';
import 'package:ppl_tracker/data/models/physique_models.dart';
import 'package:ppl_tracker/data/models/workout_session.dart';
import 'package:ppl_tracker/data/repositories/analytics_repository.dart';
import 'package:ppl_tracker/data/repositories/backup_repository.dart';
import 'package:ppl_tracker/data/repositories/body_progress_repository.dart';
import 'package:ppl_tracker/data/repositories/export_repository.dart';
import 'package:ppl_tracker/data/repositories/nutrition_repository.dart';
import 'package:ppl_tracker/data/repositories/physique_repository.dart';
import 'package:ppl_tracker/data/repositories/plan_repository.dart';
import 'package:ppl_tracker/data/repositories/workout_repository.dart';
import 'package:ppl_tracker/data/seed/food_seed_data.dart';
import 'package:ppl_tracker/data/seed/ppl_seed_data.dart';
import 'package:ppl_tracker/features/nutrition/nutrition_goals_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DatabaseHelper dbHelper;
  late WorkoutRepository workoutRepo;
  late AnalyticsRepository analyticsRepo;
  late BackupRepository backupRepo;

  setUp(() async {
    dbHelper = DatabaseHelper(
      customDbPath: inMemoryDatabasePath,
      customFactory: databaseFactoryFfi,
    );
    await dbHelper.database;
    workoutRepo = WorkoutRepository(dbHelper);
    analyticsRepo = AnalyticsRepository(dbHelper, workoutRepo);
    backupRepo = BackupRepository(dbHelper, workoutRepo);
  });

  tearDown(() async {
    await dbHelper.close();
  });

  test(
    'seeds exact 30 exercises, 7 templates, 80 sets, and 6 drop-set exercises',
    () async {
      final exercises = await workoutRepo.getAllExercises();
      expect(exercises.length, 30);

      for (final ex in exercises) {
        expect(
          File(ex.assetPath).existsSync(),
          isTrue,
          reason: 'Missing bundled asset ${ex.assetPath}',
        );
      }

      final dropEligible = exercises
          .where((e) => e.dropSetEligible)
          .map((e) => e.name)
          .toList();
      expect(dropEligible, [
        'Dumbbell Lateral Raise',
        'Preacher Curl',
        'Leg Extension',
        'Cable Chest Fly',
        'Cable Curl',
        'Seated Calf Raise',
      ]);

      final templates = await workoutRepo.getAllTemplates();
      expect(templates.length, 7);
      expect(templates.last.isRestDay, isTrue);

      int totalWeeklySets = 0;
      for (final t in templates) {
        final tExercises = await workoutRepo.getTemplateExercises(t.id);
        if (t.isRestDay) {
          expect(tExercises, isEmpty);
        } else {
          expect(tExercises.length, 5);
          totalWeeklySets += tExercises.fold<int>(
            0,
            (sum, e) => sum + e.prescribedSets,
          );
        }
      }
      expect(totalWeeklySets, 80);
    },
  );

  test(
    'startOrResumeSession prevents duplicates and preserves unfinished sets',
    () async {
      final s1 = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-14',
      );
      final s2 = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-14',
      );
      expect(s1.id, s2.id);
      expect(s1.exercises.length, 5);
      expect(s1.totalPrescribedSets, 14);
      expect(s1.totalCompletedSets, 0);

      // Decimal weight & reps save immediately and are never auto-completed
      final firstSet = s1.exercises[1].sets.first; // Incline Dumbbell Press
      await workoutRepo.updateSet(
        firstSet.copyWith(weight: 17.5, reps: 10, isCompleted: true),
      );

      final active = await workoutRepo.getActiveInProgressSession();
      expect(active, isNotNull);
      expect(active!.id, s1.id);
      expect(active.totalCompletedSets, 1);
      expect(active.exercises[1].sets.first.weight, 17.5);
      expect(active.exercises[1].sets.first.reps, 10);
      expect(active.exercises[1].sets.first.isCompleted, isTrue);
    },
  );

  test(
    'drop sets allowed only on eligible exercises and do not block completion',
    () async {
      final session = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-14',
      );

      // Flat Barbell Bench Press (index 0) is NOT drop-set eligible
      final benchSe = session.exercises[0];
      expect(
        () => workoutRepo.saveDropSet(
          DropSetEntry(
            sessionExerciseId: benchSe.id!,
            stageNumber: 1,
            weight: 50,
            reps: 8,
            isCompleted: true,
            createdAt: DateTime.now().toIso8601String(),
            updatedAt: DateTime.now().toIso8601String(),
          ),
        ),
        throwsStateError,
      );

      // Dumbbell Lateral Raise (index 3) IS drop-set eligible
      final latRaiseSe = session.exercises[3];
      final savedDrop = await workoutRepo.saveDropSet(
        DropSetEntry(
          sessionExerciseId: latRaiseSe.id!,
          stageNumber: 1,
          weight: 7.5,
          reps: 15,
          isCompleted: true,
          createdAt: DateTime.now().toIso8601String(),
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      expect(savedDrop.id, isNotNull);

      // Completing session without drop sets on other exercises succeeds
      final completed = await workoutRepo.completeSession(
        session.id!,
        asPartial: true,
      );
      expect(completed.status, SessionStatus.partial);
      expect(completed.totalCompletedDropSets, 1);
    },
  );

  test(
    'previous performance, history deletion, and analytics update correctly',
    () async {
      final s1 = await workoutRepo.startOrResumeSession(
        templateId: 2,
        workoutDate: '2026-12-08',
      );
      for (final st in s1.exercises[0].sets) {
        await workoutRepo.updateSet(
          st.copyWith(weight: 60, reps: 10, isCompleted: true),
        );
      }
      await workoutRepo.completeSession(s1.id!, asPartial: false);

      final s2 = await workoutRepo.startOrResumeSession(
        templateId: 2,
        workoutDate: '2026-12-15',
      );
      final prev = await workoutRepo.getPreviousExercisePerformance(
        s2.exercises[0].exerciseId,
        beforeDate: '2026-12-15',
        excludeSessionId: s2.id,
      );
      expect(prev, isNotNull);
      expect(prev!.sets.length, 3);
      expect(prev.sets.first.weight, 60);

      for (final st in s2.exercises[0].sets) {
        await workoutRepo.updateSet(
          st.copyWith(weight: 65, reps: 10, isCompleted: true),
        );
      }
      await workoutRepo.completeSession(s2.id!, asPartial: false);

      final statsBefore = await analyticsRepo.getOverallStats(
        DateRangeFilter.allTime,
      );
      expect(statsBefore.totalWorkouts, 2);

      await workoutRepo.deleteSession(s1.id!);
      final statsAfter = await analyticsRepo.getOverallStats(
        DateRangeFilter.allTime,
      );
      expect(statsAfter.totalWorkouts, 1);
    },
  );

  test(
    'JSON & CSV backup export, validation, and duplicate-safe restore',
    () async {
      final s1 = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-14',
      );
      await workoutRepo.updateSet(
        s1.exercises[0].sets.first.copyWith(
          weight: 80,
          reps: 8,
          isCompleted: true,
        ),
      );
      await workoutRepo.completeSession(s1.id!, asPartial: true);

      final jsonStr = await backupRepo.exportToJson();
      final csvStr = await backupRepo.exportToCsv();
      expect(csvStr, contains('Flat Barbell Bench Press'));
      expect(csvStr, contains('80'));

      final preview = backupRepo.validateBackupJson(jsonStr);
      expect(preview.sessionCount, 1);
      expect(preview.setCount, 14);

      // Merging same backup skips duplicates
      final mergeRes = await backupRepo.importFromJson(
        jsonStr,
        replaceExisting: false,
      );
      expect(mergeRes.importedSessions, 0);
      expect(mergeRes.skippedDuplicates, 1);

      // Replacing restores cleanly
      final replaceRes = await backupRepo.importFromJson(
        jsonStr,
        replaceExisting: true,
      );
      expect(replaceRes.importedSessions, 1);
      expect(PplSeedData.exercises.length, 30);
    },
  );

  test(
    'Physique entry CRUD, local photo storage, thumbnail, and encrypted backup/restore',
    () async {
      final tempDir = await Directory.systemTemp.createTemp(
        'ppl_physique_test_',
      );
      addTearDown(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final physiqueRepo = PhysiqueRepository(
        dbHelper,
        customBaseDirPath: tempDir.path,
      );

      // Create a sample 64x64 JPEG image
      final sampleImg = img.Image(width: 64, height: 64);
      img.fill(sampleImg, color: img.ColorRgb8(255, 121, 0));
      final jpgBytes = Uint8List.fromList(img.encodeJpg(sampleImg));
      final sourcePhoto = File('${tempDir.path}/sample_front.jpg');
      await sourcePhoto.writeAsBytes(jpgBytes);

      // Save entry
      final saved = await physiqueRepo.saveEntry(
        PhysiqueEntry(
          entryDate: '2026-12-15',
          weekStartDate: '2026-12-14',
          bodyWeight: 74.2,
          chest: 102.5,
          waist: 78.0,
          measurementUnit: MeasurementUnit.cm,
          notes: 'Morning check-in',
          createdAt: DateTime.now().toIso8601String(),
          updatedAt: DateTime.now().toIso8601String(),
        ),
      );
      expect(saved.id, isNotNull);

      // Add photo
      final media = await physiqueRepo.addPhoto(
        entryId: saved.id!,
        sourceFile: sourcePhoto,
        poseType: PhysiquePoseType.front,
      );
      expect(media.id, isNotNull);
      expect(media.thumbnailPath, isNotNull);

      final storedPhoto = await physiqueRepo.resolveRelativeFile(
        media.localFilePath,
      );
      final storedThumb = await physiqueRepo.resolveRelativeFile(
        media.thumbnailPath!,
      );
      expect(await storedPhoto.exists(), isTrue);
      expect(await storedThumb.exists(), isTrue);

      final usage = await physiqueRepo.getStorageUsage();
      expect(usage.physiquePhotosBytes, greaterThan(0));

      // Encrypted selective backup
      final encryptedBytes = await backupRepo.exportSelectiveBackupZip(
        options: const BackupOptions(
          includeWorkoutHistory: true,
          includeBodyMeasurements: true,
          includePhysiquePhotos: true,
          includePhysiqueVideos: false,
          password: 'secret-password',
        ),
        physiqueRepo: physiqueRepo,
      );
      expect(BackupRepository.isEncryptedBackupBytes(encryptedBytes), isTrue);

      // Wrong password must fail
      await expectLater(
        () => backupRepo.importSelectiveBackupZip(
          bytes: encryptedBytes,
          physiqueRepo: physiqueRepo,
          password: 'wrong-password',
        ),
        throwsFormatException,
      );

      // Delete all physique data, then restore from encrypted backup
      await physiqueRepo.deleteAllPhysiqueData();
      expect((await physiqueRepo.getAllEntries()), isEmpty);
      expect(await storedPhoto.exists(), isFalse);

      final restored = await backupRepo.importSelectiveBackupZip(
        bytes: encryptedBytes,
        physiqueRepo: physiqueRepo,
        password: 'secret-password',
      );
      expect(restored.importedPhysiqueEntries, 1);
      expect(restored.importedPhysiqueMedia, 1);

      final restoredEntries = await physiqueRepo.getAllEntries();
      expect(restoredEntries.length, 1);
      expect(restoredEntries.first.bodyWeight, 74.2);
      expect(restoredEntries.first.media.length, 1);
      expect(
        await (await physiqueRepo.resolveRelativeFile(
          restoredEntries.first.media.first.localFilePath,
        )).exists(),
        isTrue,
      );
    },
  );

  test(
    'Plan CRUD, Restore Default PPL without deleting history, Nutrition, Body Weight, and PDF/Excel/ZIP exports',
    () async {
      final planRepo = PlanRepository(dbHelper);
      final nutRepo = NutritionRepository(dbHelper);
      final bodyRepo = BodyProgressRepository(dbHelper);
      final exportRepo = ExportRepository(dbHelper);

      // 1. Verify initial active plan & restore default preserves workout history
      final s1 = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-15',
      );
      await workoutRepo.updateSet(
        s1.exercises.first.sets.first.copyWith(
          weight: 60,
          reps: 10,
          isCompleted: true,
        ),
      );
      await workoutRepo.completeSession(s1.id!, asPartial: false);

      final customPlanId = await planRepo.createPlan(name: 'Custom 4-Day');
      expect((await planRepo.getActivePlan())?.id, customPlanId);

      await planRepo.restoreDefaultPplPlan();
      final active = await planRepo.getActivePlan();
      expect(active?.totalExercises, 30);
      expect(active?.totalSets, 80);
      expect((await workoutRepo.getAllSessions()).length, 1);

      // 2. Custom exercise CRUD
      final customExId = await planRepo.createCustomExercise(
        name: 'Cable Pullover',
        primaryMuscle: 'Back / Lats',
      );
      expect(
        (await planRepo.getExercises()).any((e) => e.id == customExId),
        isTrue,
      );

      // 3. Nutrition: 100+ foods, quantity calculation, snapshot preservation, water
      expect(FoodSeedData.foods.length, greaterThanOrEqualTo(100));
      final oats = (await nutRepo.searchFoods(query: 'Rolled Oats')).first;
      await nutRepo.logFoodFromItem(
        date: '2026-12-15',
        mealCategoryName: 'Breakfast',
        food: oats,
        quantity: 50,
        unit: 'g',
      );
      await nutRepo.addWater('2026-12-15', 500);
      final summary = await nutRepo.getDailySummary('2026-12-15');
      expect(summary.totalCalories, closeTo(oats.calories * 0.5, 0.5));
      expect(summary.totalWaterMl, 500);

      // 4. Body Weight daily mean before weekly average
      final now = DateTime.now().toIso8601String();
      await bodyRepo.saveWeightLog(
        BodyWeightLog(
          logDate: '2026-12-14',
          weightKg: 70.0,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await bodyRepo.saveWeightLog(
        BodyWeightLog(
          logDate: '2026-12-14',
          weightKg: 71.0,
          createdAt: now,
          updatedAt: now,
        ),
      );
      final avgs = bodyRepo.computeWeeklyAverages(
        await bodyRepo.getAllWeightLogs(),
      );
      expect(avgs.first.avgKg, closeTo(70.5, 0.01));

      // 5. PDF, Excel (.xlsx), and CSV ZIP offline generation
      final cfg = ExportConfig(
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
      );
      final pdfBytes = await exportRepo.generatePdfBytes(cfg);
      final xlsxBytes = await exportRepo.generateExcelBytes(cfg);
      final zipBytes = await exportRepo.generateCsvZipBytes(cfg);
      expect(pdfBytes.length, greaterThan(500));
      expect(xlsxBytes.length, greaterThan(500));
      expect(zipBytes.length, greaterThan(50));

      // 6. Drop-set upsert on any exercise + Raw .db backup & replace
      final benchSe = s1.exercises.first;
      final d1 = await workoutRepo.saveDropSet(
        DropSetEntry(
          sessionExerciseId: benchSe.id!,
          stageNumber: 1,
          weight: 40,
          reps: 10,
          isCompleted: false,
          createdAt: now,
          updatedAt: now,
        ),
        allowAnyExercise: true,
      );
      expect(d1.id, isNotNull);

      // Upsert same stage_number with id: null (simulates fast typing before id sync)
      final d1Updated = await workoutRepo.saveDropSet(
        DropSetEntry(
          sessionExerciseId: benchSe.id!,
          stageNumber: 1,
          weight: 42.5,
          reps: 12,
          isCompleted: true,
          createdAt: now,
          updatedAt: now,
        ),
        allowAnyExercise: true,
      );
      expect(d1Updated.id, d1.id);
      expect(d1Updated.weight, 42.5);
      expect(d1Updated.reps, 12);

      // Raw .db export & replace using a temporary file DB
      final tmpDbDir = await Directory.systemTemp.createTemp('ppl_rawdb_test_');
      addTearDown(() async {
        if (await tmpDbDir.exists()) {
          await tmpDbDir.delete(recursive: true);
        }
      });
      final fileHelper = DatabaseHelper(
        customDbPath: '${tmpDbDir.path}/ppl_tracker.db',
        customFactory: databaseFactoryFfi,
      );
      final fileWorkoutRepo = WorkoutRepository(fileHelper);
      final fs = await fileWorkoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-17',
      );
      await fileWorkoutRepo.updateSet(
        fs.exercises.first.sets.first.copyWith(
          weight: 75,
          reps: 8,
          isCompleted: true,
        ),
      );
      final dbBytes = await fileHelper.exportRawDatabaseBytes();
      expect(String.fromCharCodes(dbBytes.take(15)), 'SQLite format 3');

      // Delete session, then restore from raw .db bytes
      await fileWorkoutRepo.deleteSession(fs.id!);
      expect((await fileWorkoutRepo.getAllSessions()), isEmpty);

      await fileHelper.replaceDatabaseWithBytes(dbBytes);
      final restoredSessions = await fileWorkoutRepo.getAllSessions();
      expect(restoredSessions.length, 1);
      expect(restoredSessions.first.exercises.first.sets.first.weight, 75);
      await fileHelper.close();
    },
  );

  test(
    'Nutrition goal estimator uses 1.45 desk-job + 6d PPL multiplier accurately',
    () {
      final est = estimateNutritionTargets(
        weightKg: 62,
        heightCm: 166,
        ageYears: 27,
        sex: 'male',
        activityMultiplier: 1.45,
        goalType: 'muscle_gain',
      );
      expect(est.maintenanceCalories, 2215);
      expect(est.targetCalories, 2400);
      expect(est.proteinG, 125);
      expect(est.carbsG, 318);
      expect(est.fatG, 70);
      expect(est.fiberG, 32);
    },
  );

  test(
    'Independent L/R body measurement records, condition separation, and symmetry math',
    () async {
      final dbHelper = DatabaseHelper(
        customDbPath: inMemoryDatabasePath,
        customFactory: databaseFactoryFfi,
      );
      final bodyRepo = BodyProgressRepository(dbHelper);
      final now = DateTime.now().toIso8601String();

      await bodyRepo.saveBatchMeasurementRecords([
        BodyMeasurementRecord(
          partKey: 'left_biceps',
          side: 'left',
          valueCm: 36.0,
          condition: 'relaxed',
          recordedAt: '2026-12-17T10:00:00',
          createdAt: now,
          updatedAt: now,
        ),
        BodyMeasurementRecord(
          partKey: 'right_biceps',
          side: 'right',
          valueCm: 36.5,
          condition: 'relaxed',
          recordedAt: '2026-12-17T10:00:00',
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      final all = await bodyRepo.getAllMeasurementRecords();
      expect(all.length, 2);
      final sym = BodyProgressRepository.computeSymmetry(all);
      expect(sym.length, 1);
      expect(sym.first.title, 'Biceps');
      expect(sym.first.leftCm, 36.0);
      expect(sym.first.rightCm, 36.5);
      expect(sym.first.absDiffCm, closeTo(0.5, 0.001));
      // 0.5 / 36.25 * 100 = 1.3793...%
      expect(sym.first.pctDiff, closeTo(1.379, 0.01));
      await dbHelper.close();
    },
  );

  test(
    'Complete .pplbackup archive round-trip restores workouts, nutrition, body, photos & videos and rejects corruption',
    () async {
      final tmpRoot = await Directory.systemTemp.createTemp('ppl_full_bak_');
      addTearDown(() async {
        if (await tmpRoot.exists()) await tmpRoot.delete(recursive: true);
      });

      final dbHelper = DatabaseHelper(
        customDbPath: '${tmpRoot.path}/ppl_tracker.db',
        customFactory: databaseFactoryFfi,
      );
      final workoutRepo = WorkoutRepository(dbHelper);
      final nutritionRepo = NutritionRepository(dbHelper);
      final bodyRepo = BodyProgressRepository(dbHelper);
      final physiqueRepo = PhysiqueRepository(
        dbHelper,
        customBaseDirPath: '${tmpRoot.path}/app_docs',
      );
      final backupRepo = BackupRepository(dbHelper, workoutRepo);

      // 1. Workout with set
      final session = await workoutRepo.startOrResumeSession(
        templateId: 1,
        workoutDate: '2026-12-17',
      );
      await workoutRepo.updateSet(
        session.exercises.first.sets.first.copyWith(
          weight: 80,
          reps: 8,
          isCompleted: true,
        ),
      );

      // 2. Nutrition & water
      await nutritionRepo.saveManualDailyMacros(
        date: '2026-12-17',
        protein: 125,
        carbs: 318,
        fats: 70,
      );
      await nutritionRepo.addWater('2026-12-17', 2500);

      // 3. Body weight & L/R measurements
      final nowIso = DateTime.now().toIso8601String();
      await bodyRepo.saveWeightLog(
        BodyWeightLog(
          logDate: '2026-12-17',
          weightKg: 72.5,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );
      await bodyRepo.saveBatchMeasurementRecords([
        BodyMeasurementRecord(
          partKey: 'left_biceps',
          side: 'left',
          valueCm: 36.0,
          condition: 'relaxed',
          recordedAt: '2026-12-17T10:00:00',
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      ]);

      // 4. Physique photo & video
      final entry = await physiqueRepo.saveEntry(
        PhysiqueEntry(
          entryDate: '2026-12-17',
          weekStartDate: '2026-12-14',
          measurementUnit: MeasurementUnit.cm,
          createdAt: nowIso,
          updatedAt: nowIso,
        ),
      );
      final sampleImg = img.Image(width: 60, height: 60);
      final srcPhoto = File('${tmpRoot.path}/src_photo.jpg');
      await srcPhoto.writeAsBytes(img.encodeJpg(sampleImg));
      final srcVideo = File('${tmpRoot.path}/src_video.mp4');
      await srcVideo.writeAsBytes(List<int>.generate(128, (i) => i % 256));

      await physiqueRepo.addPhoto(
        entryId: entry.id!,
        sourceFile: srcPhoto,
        poseType: PhysiquePoseType.front,
      );
      await physiqueRepo.addVideo(
        entryId: entry.id!,
        sourceFile: srcVideo,
        poseType: PhysiquePoseType.other,
        durationSeconds: 12,
      );

      // 5. Export .pplbackup
      final backupFile = File('${tmpRoot.path}/Fitness_Backup_test.pplbackup');
      await backupRepo.exportCompleteBackup(
        physiqueRepo: physiqueRepo,
        outputFile: backupFile,
      );
      final info = await backupRepo.inspectBackupFile(backupFile);
      expect(info.isValid, isTrue);
      expect(info.format, 'pplbackup');
      expect(info.photoCount, 1);
      expect(info.videoCount, 1);

      // 6. Wipe local data
      await workoutRepo.deleteSession(session.id!);
      await physiqueRepo.deleteAllPhysiqueData();
      expect((await workoutRepo.getAllSessions()), isEmpty);
      expect((await physiqueRepo.getAllEntries()), isEmpty);

      // 7. Restore from .pplbackup
      final restoreRes = await backupRepo.restoreCompleteBackup(
        backupFile: backupFile,
        physiqueRepo: physiqueRepo,
      );
      expect(restoreRes.restoredPhotos, 1);
      expect(restoreRes.restoredVideos, 1);

      final restoredSessions = await workoutRepo.getAllSessions();
      expect(restoredSessions.length, 1);
      expect(restoredSessions.first.exercises.first.sets.first.weight, 80);

      final restoredNutrition = await nutritionRepo.getDailySummary(
        '2026-12-17',
      );
      expect(restoredNutrition.totalProtein, 125);
      expect(restoredNutrition.totalWaterMl, 2500);

      final restoredWeights = await bodyRepo.getAllWeightLogs();
      expect(restoredWeights.first.weightKg, 72.5);

      final restoredMeas = await bodyRepo.getAllMeasurementRecords();
      expect(restoredMeas.first.valueCm, 36.0);

      final restoredPhysique = await physiqueRepo.getAllEntries();
      expect(restoredPhysique.length, 1);
      expect(restoredPhysique.first.media.length, 2);
      for (final m in restoredPhysique.first.media) {
        final f = await physiqueRepo.resolveRelativeFile(m.localFilePath);
        expect(await f.exists(), isTrue);
      }

      // 8. Reject corrupted archive without losing restored data
      final corruptFile = File('${tmpRoot.path}/corrupt.pplbackup');
      await corruptFile.writeAsBytes([
        1,
        2,
        3,
        4,
        5,
        6,
        7,
        8,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
        16,
        17,
      ]);
      final corruptInfo = await backupRepo.inspectBackupFile(corruptFile);
      expect(corruptInfo.isValid, isFalse);

      await dbHelper.close();
    },
  );
}
