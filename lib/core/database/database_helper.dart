import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../data/seed/food_seed_data.dart';
import '../../data/seed/ppl_seed_data.dart';

class DatabaseHelper {
  DatabaseHelper({this.customDbPath, this.customFactory});

  static const String dbFileName = 'ppl_tracker.db';
  static const int currentVersion = 5;
  static const MethodChannel _storageChannel = MethodChannel(
    'com.ppltracker/storage',
  );

  final String? customDbPath;
  final DatabaseFactory? customFactory;

  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final factory = customFactory ?? databaseFactory;
    final String dbPath;
    if (customDbPath != null) {
      dbPath = customDbPath!;
    } else {
      final dir = await getApplicationSupportDirectory();
      dbPath = p.join(dir.path, dbFileName);
    }

    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: currentVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );

    if (customDbPath == null &&
        !kIsWeb &&
        defaultTargetPlatform == TargetPlatform.iOS) {
      await _excludeFromICloudBackup(dbPath);
    }

    return db;
  }

  Future<void> _excludeFromICloudBackup(String dbPath) async {
    try {
      await _storageChannel.invokeMethod<void>('excludeFromBackup', {
        'paths': [dbPath, '$dbPath-wal', '$dbPath-shm'],
      });
    } on MissingPluginException {
      // Safe fallback in test or non-iOS environments.
    } catch (_) {
      // Non-fatal if OS rejects attribute on non-existent sidecar files.
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.transaction((txn) async {
      await txn.execute('''
        CREATE TABLE exercises (
          id INTEGER PRIMARY KEY,
          name TEXT NOT NULL UNIQUE,
          asset_path TEXT NOT NULL,
          primary_muscle TEXT NOT NULL,
          secondary_muscles TEXT NOT NULL DEFAULT '',
          default_weight_type TEXT NOT NULL,
          is_unilateral INTEGER NOT NULL DEFAULT 0 CHECK (is_unilateral IN (0, 1)),
          drop_set_eligible INTEGER NOT NULL DEFAULT 0 CHECK (drop_set_eligible IN (0, 1)),
          notes TEXT NOT NULL DEFAULT '',
          equipment_type TEXT NOT NULL DEFAULT 'machine',
          is_custom INTEGER NOT NULL DEFAULT 0,
          is_archived INTEGER NOT NULL DEFAULT 0,
          custom_image_path TEXT,
          custom_thumbnail_path TEXT,
          default_sets INTEGER NOT NULL DEFAULT 3,
          default_rep_min INTEGER NOT NULL DEFAULT 8,
          default_rep_max INTEGER NOT NULL DEFAULT 12,
          default_rest TEXT NOT NULL DEFAULT '60–90 sec',
          default_drop_stages INTEGER NOT NULL DEFAULT 1
        )
      ''');

      await txn.execute('''
        CREATE TABLE workout_templates (
          id INTEGER PRIMARY KEY,
          weekday INTEGER NOT NULL UNIQUE CHECK (weekday BETWEEN 1 AND 7),
          name TEXT NOT NULL,
          subtitle TEXT NOT NULL,
          category TEXT NOT NULL CHECK (category IN ('push', 'pull', 'legs', 'rest')),
          target_muscles TEXT NOT NULL,
          estimated_duration_label TEXT NOT NULL DEFAULT '~45–60 min'
        )
      ''');

      await txn.execute('''
        CREATE TABLE workout_template_exercises (
          id INTEGER PRIMARY KEY,
          template_id INTEGER NOT NULL,
          exercise_id INTEGER NOT NULL,
          sort_order INTEGER NOT NULL,
          prescribed_sets INTEGER NOT NULL CHECK (prescribed_sets > 0),
          rep_range_min INTEGER NOT NULL CHECK (rep_range_min > 0),
          rep_range_max INTEGER NOT NULL CHECK (rep_range_max >= rep_range_min),
          rest_reference TEXT NOT NULL,
          drop_set_eligible INTEGER NOT NULL DEFAULT 0 CHECK (drop_set_eligible IN (0, 1)),
          FOREIGN KEY (template_id) REFERENCES workout_templates (id) ON DELETE CASCADE,
          FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE RESTRICT,
          UNIQUE (template_id, sort_order)
        )
      ''');

      await txn.execute('''
        CREATE TABLE workout_sessions (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          template_id INTEGER NOT NULL,
          workout_date TEXT NOT NULL,
          status TEXT NOT NULL CHECK (status IN ('in_progress', 'completed', 'partial')),
          started_at TEXT NOT NULL,
          completed_at TEXT,
          notes TEXT NOT NULL DEFAULT '',
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (template_id) REFERENCES workout_templates (id) ON DELETE RESTRICT
        )
      ''');

      await txn.execute('''
        CREATE TABLE session_exercises (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          session_id INTEGER NOT NULL,
          exercise_id INTEGER NOT NULL,
          sort_order INTEGER NOT NULL,
          prescribed_sets INTEGER NOT NULL CHECK (prescribed_sets > 0),
          rep_range_min INTEGER NOT NULL CHECK (rep_range_min > 0),
          rep_range_max INTEGER NOT NULL CHECK (rep_range_max >= rep_range_min),
          rest_reference TEXT NOT NULL DEFAULT '',
          weight_type TEXT NOT NULL,
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (session_id) REFERENCES workout_sessions (id) ON DELETE CASCADE,
          FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE RESTRICT,
          UNIQUE (session_id, sort_order)
        )
      ''');

      await txn.execute('''
        CREATE TABLE workout_sets (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          session_exercise_id INTEGER NOT NULL,
          set_number INTEGER NOT NULL CHECK (set_number > 0),
          weight REAL CHECK (weight IS NULL OR weight >= 0),
          reps INTEGER CHECK (reps IS NULL OR reps >= 0),
          is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (session_exercise_id) REFERENCES session_exercises (id) ON DELETE CASCADE,
          UNIQUE (session_exercise_id, set_number)
        )
      ''');

      await txn.execute('''
        CREATE TABLE drop_sets (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          session_exercise_id INTEGER NOT NULL,
          stage_number INTEGER NOT NULL CHECK (stage_number > 0),
          weight REAL CHECK (weight IS NULL OR weight >= 0),
          reps INTEGER CHECK (reps IS NULL OR reps >= 0),
          is_completed INTEGER NOT NULL DEFAULT 0 CHECK (is_completed IN (0, 1)),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          FOREIGN KEY (session_exercise_id) REFERENCES session_exercises (id) ON DELETE CASCADE,
          UNIQUE (session_exercise_id, stage_number)
        )
      ''');

      await txn.execute('''
        CREATE TABLE app_settings (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');

      // Indexes for fast offline queries
      await txn.execute(
        'CREATE INDEX idx_sessions_date ON workout_sessions (workout_date)',
      );
      await txn.execute(
        'CREATE INDEX idx_sessions_template ON workout_sessions (template_id, workout_date)',
      );
      await txn.execute(
        'CREATE INDEX idx_session_exercises_session ON session_exercises (session_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_session_exercises_exercise ON session_exercises (exercise_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_workout_sets_se ON workout_sets (session_exercise_id)',
      );
      await txn.execute(
        'CREATE INDEX idx_drop_sets_se ON drop_sets (session_exercise_id)',
      );

      // Seed predefined 30 exercises & 7 weekday templates exactly once
      for (final exercise in PplSeedData.exercises) {
        await txn.insert('exercises', exercise.toMap());
      }
      for (final template in PplSeedData.templates) {
        await txn.insert('workout_templates', template.toMap());
      }
      for (final te in PplSeedData.templateExercises) {
        await txn.insert('workout_template_exercises', te.toMap());
      }

      final now = DateTime.now().toIso8601String();
      await txn.insert('app_settings', {
        'key': 'seed_version',
        'value': '1',
        'updated_at': now,
      });
      await txn.insert('app_settings', {
        'key': 'haptics_enabled',
        'value': 'true',
        'updated_at': now,
      });
      await txn.insert('app_settings', {
        'key': 'weight_unit',
        'value': 'kg',
        'updated_at': now,
      });
      await txn.insert('app_settings', {
        'key': 'physique_biometric_lock',
        'value': 'false',
        'updated_at': now,
      });
      await txn.insert('app_settings', {
        'key': 'physique_privacy_mode',
        'value': 'false',
        'updated_at': now,
      });

      await _createPhysiqueTables(txn);
      await _upgradeToV3(txn);
      await _upgradeToV4(txn);
      await _upgradeToV5(txn);
    });
  }

  Future<void> _createPhysiqueTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS physique_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_date TEXT NOT NULL,
        week_start_date TEXT NOT NULL,
        body_weight REAL CHECK (body_weight IS NULL OR body_weight >= 0),
        chest REAL CHECK (chest IS NULL OR chest >= 0),
        waist REAL CHECK (waist IS NULL OR waist >= 0),
        left_biceps REAL CHECK (left_biceps IS NULL OR left_biceps >= 0),
        right_biceps REAL CHECK (right_biceps IS NULL OR right_biceps >= 0),
        shoulders REAL CHECK (shoulders IS NULL OR shoulders >= 0),
        thighs REAL CHECK (thighs IS NULL OR thighs >= 0),
        calves REAL CHECK (calves IS NULL OR calves >= 0),
        hips REAL CHECK (hips IS NULL OR hips >= 0),
        measurement_unit TEXT NOT NULL DEFAULT 'cm' CHECK (measurement_unit IN ('cm', 'in')),
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS physique_media (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entry_id INTEGER NOT NULL,
        media_type TEXT NOT NULL CHECK (media_type IN ('photo', 'video')),
        pose_type TEXT NOT NULL CHECK (pose_type IN ('front', 'side', 'back', 'other')),
        local_file_path TEXT NOT NULL,
        thumbnail_path TEXT,
        file_size_bytes INTEGER NOT NULL DEFAULT 0,
        duration_seconds INTEGER,
        created_at TEXT NOT NULL,
        FOREIGN KEY (entry_id) REFERENCES physique_entries (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_physique_entries_date ON physique_entries (entry_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_physique_entries_week ON physique_entries (week_start_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_physique_media_entry ON physique_media (entry_id)',
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.transaction((txn) async {
        await _createPhysiqueTables(txn);
        final now = DateTime.now().toIso8601String();
        await txn.insert('app_settings', {
          'key': 'physique_biometric_lock',
          'value': 'false',
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert('app_settings', {
          'key': 'physique_privacy_mode',
          'value': 'false',
          'updated_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      });
    }
    if (oldVersion < 3) {
      await db.transaction((txn) async {
        await _upgradeToV3(txn);
      });
    }
    if (oldVersion < 4) {
      await db.transaction((txn) async {
        await _upgradeToV4(txn);
      });
    }
    if (oldVersion < 5) {
      await db.transaction((txn) async {
        await _upgradeToV5(txn);
      });
    }
  }

  Future<void> _addColumnIfMissing(
    DatabaseExecutor db,
    String table,
    String column,
    String definition,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final exists = cols.any((c) => c['name'] == column);
    if (!exists) {
      await db.execute('ALTER TABLE $table ADD COLUMN $column $definition');
    }
  }

  Future<void> _upgradeToV3(DatabaseExecutor db) async {
    final now = DateTime.now().toIso8601String();

    // 1. Extend exercises table for full CRUD & custom images
    await _addColumnIfMissing(
      db,
      'exercises',
      'equipment_type',
      "TEXT NOT NULL DEFAULT 'machine'",
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'is_custom',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'is_archived',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(db, 'exercises', 'custom_image_path', 'TEXT');
    await _addColumnIfMissing(db, 'exercises', 'custom_thumbnail_path', 'TEXT');
    await _addColumnIfMissing(
      db,
      'exercises',
      'default_sets',
      'INTEGER NOT NULL DEFAULT 3',
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'default_rep_min',
      'INTEGER NOT NULL DEFAULT 8',
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'default_rep_max',
      'INTEGER NOT NULL DEFAULT 12',
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'default_rest',
      "TEXT NOT NULL DEFAULT '60–90 sec'",
    );
    await _addColumnIfMissing(
      db,
      'exercises',
      'default_drop_stages',
      'INTEGER NOT NULL DEFAULT 1',
    );

    // 2. Extend historical snapshot columns on sessions, session_exercises & drop_sets
    await _addColumnIfMissing(db, 'workout_sessions', 'plan_id', 'INTEGER');
    await _addColumnIfMissing(db, 'workout_sessions', 'plan_name', 'TEXT');
    await _addColumnIfMissing(db, 'workout_sessions', 'workout_name', 'TEXT');
    await _addColumnIfMissing(db, 'session_exercises', 'exercise_name', 'TEXT');
    await _addColumnIfMissing(
      db,
      'session_exercises',
      'primary_muscle',
      'TEXT',
    );
    await _addColumnIfMissing(
      db,
      'session_exercises',
      'drop_set_enabled',
      'INTEGER NOT NULL DEFAULT 0',
    );
    await _addColumnIfMissing(db, 'drop_sets', 'parent_set_number', 'INTEGER');

    // 3. Multi-plan & custom workout day tables
    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        is_default_builtin INTEGER NOT NULL DEFAULT 0 CHECK (is_default_builtin IN (0, 1)),
        is_active INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
        version INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS workout_days (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL,
        weekday INTEGER NOT NULL CHECK (weekday BETWEEN 1 AND 7),
        name TEXT NOT NULL,
        subtitle TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'push',
        target_muscles TEXT NOT NULL DEFAULT '',
        estimated_duration_label TEXT NOT NULL DEFAULT '~45–60 min',
        is_rest_day INTEGER NOT NULL DEFAULT 0 CHECK (is_rest_day IN (0, 1)),
        FOREIGN KEY (plan_id) REFERENCES workout_plans (id) ON DELETE CASCADE,
        UNIQUE (plan_id, weekday)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS plan_day_exercises (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        day_id INTEGER NOT NULL,
        exercise_id INTEGER NOT NULL,
        sort_order INTEGER NOT NULL,
        prescribed_sets INTEGER NOT NULL CHECK (prescribed_sets > 0),
        rep_range_min INTEGER NOT NULL CHECK (rep_range_min > 0),
        rep_range_max INTEGER NOT NULL CHECK (rep_range_max >= rep_range_min),
        rest_reference TEXT NOT NULL DEFAULT '60–90 sec',
        drop_set_eligible INTEGER NOT NULL DEFAULT 0 CHECK (drop_set_eligible IN (0, 1)),
        default_drop_stages INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (day_id) REFERENCES workout_days (id) ON DELETE CASCADE,
        FOREIGN KEY (exercise_id) REFERENCES exercises (id) ON DELETE RESTRICT
      )
    ''');

    // Seed immutable built-in PPL plan + active editable working copy if empty
    final existingPlans = await db.query('workout_plans', limit: 1);
    if (existingPlans.isEmpty) {
      final builtinId = await db.insert('workout_plans', {
        'name': 'Original 6-Day PPL (Built-in)',
        'description':
            'Immutable reference 6-day Push Pull Legs plan (30 exercises, 80 sets).',
        'is_default_builtin': 1,
        'is_active': 0,
        'version': 1,
        'created_at': now,
        'updated_at': now,
      });

      final workingId = await db.insert('workout_plans', {
        'name': 'My 6-Day PPL Plan',
        'description':
            'Editable 6-day Push Pull Legs working plan (30 exercises, 80 sets).',
        'is_default_builtin': 0,
        'is_active': 1,
        'version': 1,
        'created_at': now,
        'updated_at': now,
      });

      for (final planId in [builtinId, workingId]) {
        final dayIdByTemplateId = <int, int>{};
        final templates = await db.query(
          'workout_templates',
          orderBy: 'weekday ASC',
        );
        for (final t in templates) {
          final tId = t['id'] as int;
          final cat = t['category'] as String;
          final dId = await db.insert('workout_days', {
            'plan_id': planId,
            'weekday': t['weekday'] as int,
            'name': t['name'] as String,
            'subtitle': t['subtitle'] as String,
            'category': cat,
            'target_muscles': t['target_muscles'] as String,
            'estimated_duration_label':
                (t['estimated_duration_label'] as String?) ?? '~45–60 min',
            'is_rest_day': cat == 'rest' ? 1 : 0,
          });
          dayIdByTemplateId[tId] = dId;
        }

        final teRows = await db.query(
          'workout_template_exercises',
          orderBy: 'template_id ASC, sort_order ASC',
        );
        for (final te in teRows) {
          final dayId = dayIdByTemplateId[te['template_id'] as int];
          if (dayId == null) continue;
          await db.insert('plan_day_exercises', {
            'day_id': dayId,
            'exercise_id': te['exercise_id'] as int,
            'sort_order': te['sort_order'] as int,
            'prescribed_sets': te['prescribed_sets'] as int,
            'rep_range_min': te['rep_range_min'] as int,
            'rep_range_max': te['rep_range_max'] as int,
            'rest_reference': te['rest_reference'] as String,
            'drop_set_eligible': te['drop_set_eligible'] as int,
            'default_drop_stages': 1,
          });
        }
      }
    }

    // 4. Nutrition tables
    await db.execute('''
      CREATE TABLE IF NOT EXISTS foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'General',
        prep_type TEXT NOT NULL DEFAULT 'raw',
        reference_qty REAL NOT NULL DEFAULT 100 CHECK (reference_qty > 0),
        reference_unit TEXT NOT NULL DEFAULT 'g',
        calories REAL NOT NULL DEFAULT 0,
        protein REAL NOT NULL DEFAULT 0,
        carbs REAL NOT NULL DEFAULT 0,
        fats REAL NOT NULL DEFAULT 0,
        fiber REAL NOT NULL DEFAULT 0,
        sugar REAL,
        sodium_mg REAL,
        image_path TEXT,
        source TEXT NOT NULL DEFAULT 'User',
        is_custom INTEGER NOT NULL DEFAULT 0 CHECK (is_custom IN (0, 1)),
        is_favorite INTEGER NOT NULL DEFAULT 0 CHECK (is_favorite IN (0, 1)),
        is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS meal_categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        sort_order INTEGER NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS food_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        meal_category_id INTEGER,
        meal_category_name TEXT NOT NULL,
        food_id INTEGER,
        food_name TEXT NOT NULL,
        brand TEXT NOT NULL DEFAULT '',
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        calories REAL NOT NULL DEFAULT 0,
        protein REAL NOT NULL DEFAULT 0,
        carbs REAL NOT NULL DEFAULT 0,
        fats REAL NOT NULL DEFAULT 0,
        fiber REAL NOT NULL DEFAULT 0,
        sugar REAL,
        sodium_mg REAL,
        log_time TEXT,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (food_id) REFERENCES foods (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS nutrition_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        goal_type TEXT NOT NULL DEFAULT 'muscle_gain',
        calories_target REAL NOT NULL DEFAULT 2400,
        protein_target REAL NOT NULL DEFAULT 140,
        carbs_target REAL NOT NULL DEFAULT 280,
        fats_target REAL NOT NULL DEFAULT 70,
        fiber_target REAL NOT NULL DEFAULT 30,
        water_ml_target INTEGER NOT NULL DEFAULT 3000,
        effective_date TEXT NOT NULL,
        is_estimated INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS diet_plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        is_active INTEGER NOT NULL DEFAULT 0 CHECK (is_active IN (0, 1)),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS diet_plan_days (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        diet_plan_id INTEGER NOT NULL,
        day_type TEXT NOT NULL,
        label TEXT NOT NULL,
        FOREIGN KEY (diet_plan_id) REFERENCES diet_plans (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS diet_plan_foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        diet_plan_day_id INTEGER NOT NULL,
        meal_category_name TEXT NOT NULL,
        food_id INTEGER NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        FOREIGN KEY (diet_plan_day_id) REFERENCES diet_plan_days (id) ON DELETE CASCADE,
        FOREIGN KEY (food_id) REFERENCES foods (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS saved_meals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS saved_meal_foods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        saved_meal_id INTEGER NOT NULL,
        food_id INTEGER NOT NULL,
        quantity REAL NOT NULL CHECK (quantity > 0),
        unit TEXT NOT NULL,
        FOREIGN KEY (saved_meal_id) REFERENCES saved_meals (id) ON DELETE CASCADE,
        FOREIGN KEY (food_id) REFERENCES foods (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS water_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        amount_ml INTEGER NOT NULL CHECK (amount_ml > 0),
        log_time TEXT,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplements (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        default_qty REAL NOT NULL DEFAULT 1,
        default_unit TEXT NOT NULL DEFAULT 'serving',
        notes TEXT NOT NULL DEFAULT '',
        is_archived INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS supplement_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        supplement_id INTEGER,
        supplement_name TEXT NOT NULL,
        quantity REAL NOT NULL DEFAULT 1,
        unit TEXT NOT NULL DEFAULT 'serving',
        log_date TEXT NOT NULL,
        log_time TEXT,
        is_completed INTEGER NOT NULL DEFAULT 1 CHECK (is_completed IN (0, 1)),
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        FOREIGN KEY (supplement_id) REFERENCES supplements (id) ON DELETE SET NULL
      )
    ''');

    // 5. Body weight, body measurements & export records
    await db.execute('''
      CREATE TABLE IF NOT EXISTS body_weight_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        weight_kg REAL NOT NULL CHECK (weight_kg > 0),
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS body_measurement_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        log_date TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'cm' CHECK (unit IN ('cm', 'in')),
        chest REAL,
        shoulders REAL,
        waist REAL,
        hips REAL,
        left_biceps REAL,
        right_biceps REAL,
        left_forearm REAL,
        right_forearm REAL,
        left_thigh REAL,
        right_thigh REAL,
        left_calf REAL,
        right_calf REAL,
        neck REAL,
        body_fat_pct REAL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS export_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        format TEXT NOT NULL CHECK (format IN ('pdf', 'xlsx', 'csv', 'zip')),
        file_path TEXT NOT NULL,
        date_range_label TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL
      )
    ''');

    // Indexes
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_food_logs_date ON food_logs (log_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_water_logs_date ON water_logs (log_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_supp_logs_date ON supplement_logs (log_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_weight_logs_date ON body_weight_logs (log_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_measure_logs_date ON body_measurement_logs (log_date)',
    );

    // Seed meal categories if empty
    final existingCats = await db.query('meal_categories', limit: 1);
    if (existingCats.isEmpty) {
      for (var i = 0; i < FoodSeedData.defaultMealCategories.length; i++) {
        await db.insert('meal_categories', {
          'name': FoodSeedData.defaultMealCategories[i],
          'sort_order': i + 1,
          'is_default': 1,
        });
      }
    }

    // Seed 100+ offline food library if empty
    final existingFoods = await db.query('foods', limit: 1);
    if (existingFoods.isEmpty) {
      for (final f in FoodSeedData.foods) {
        await db.insert('foods', {
          'name': f.name,
          'brand': '',
          'category': f.category,
          'prep_type': f.prepType,
          'reference_qty': f.refQty,
          'reference_unit': f.refUnit,
          'calories': f.calories,
          'protein': f.protein,
          'carbs': f.carbs,
          'fats': f.fats,
          'fiber': f.fiber,
          'source': f.source,
          'is_custom': 0,
          'is_favorite': 0,
          'is_archived': 0,
          'created_at': now,
          'updated_at': now,
        });
      }
    }

    // Seed default nutrition goal if empty
    final existingGoals = await db.query('nutrition_goals', limit: 1);
    if (existingGoals.isEmpty) {
      await db.insert('nutrition_goals', {
        'goal_type': 'muscle_gain',
        'calories_target': 2500.0,
        'protein_target': 150.0,
        'carbs_target': 300.0,
        'fats_target': 75.0,
        'fiber_target': 30.0,
        'water_ml_target': 3000,
        'effective_date': '2020-01-01',
        'is_estimated': 0,
        'created_at': now,
      });
    }

    // Seed default common supplements if empty
    final existingSupps = await db.query('supplements', limit: 1);
    if (existingSupps.isEmpty) {
      for (final s in [
        ('Whey Protein', 1.0, 'scoop'),
        ('Creatine Monohydrate', 5.0, 'g'),
        ('Multivitamin', 1.0, 'tablet'),
        ('Fish Oil (Omega-3)', 1.0, 'capsule'),
      ]) {
        await db.insert('supplements', {
          'name': s.$1,
          'default_qty': s.$2,
          'default_unit': s.$3,
          'notes': '',
          'is_archived': 0,
        });
      }
    }
  }

  Future<String?> getSetting(String key) async {
    final db = await database;
    final rows = await db.query(
      'app_settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('app_settings', {
      'key': key,
      'value': value,
      'updated_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String> getDatabasePath() async {
    if (customDbPath != null) return customDbPath!;
    final dir = await getApplicationSupportDirectory();
    return p.join(dir.path, dbFileName);
  }

  /// Flushes WAL into the main SQLite file and returns a consistent `.db` copy.
  Future<Uint8List> exportRawDatabaseBytes() async {
    final db = await database;
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {}
    final dbPath = await getDatabasePath();
    await close();
    final bytes = await File(dbPath).readAsBytes();
    await database;
    return bytes;
  }

  /// Validates an uploaded `.db` file, backs up the current database to a
  /// temporary safety file, replaces `ppl_tracker.db`, and rolls back on error.
  Future<void> replaceDatabaseWithBytes(Uint8List newBytes) async {
    if (newBytes.length < 100 ||
        String.fromCharCodes(newBytes.take(15)) != 'SQLite format 3') {
      throw const FormatException(
        'Selected file is not a valid SQLite database.',
      );
    }

    final factory = customFactory ?? databaseFactory;
    final dbPath = await getDatabasePath();
    final tmpDir = Directory.systemTemp;
    final validatePath = p.join(
      tmpDir.path,
      'ppl_validate_${DateTime.now().millisecondsSinceEpoch}.db',
    );
    final validateFile = File(validatePath);
    await validateFile.writeAsBytes(newBytes, flush: true);

    Database? checkDb;
    try {
      checkDb = await factory.openDatabase(
        validatePath,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final integrity = await checkDb.rawQuery('PRAGMA integrity_check');
      final ok =
          integrity.isNotEmpty &&
          integrity.first.values.first.toString().toLowerCase() == 'ok';
      if (!ok) {
        throw const FormatException('Database integrity check failed.');
      }
      final tables = await checkDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type='table' AND name IN ('exercises','workout_sessions')",
      );
      if (tables.length < 2) {
        throw const FormatException(
          'Database is missing required PPL Tracker tables.',
        );
      }
    } finally {
      await checkDb?.close();
      if (await validateFile.exists()) {
        await validateFile.delete();
      }
    }

    final safetyPath = '$dbPath.safety_bak';
    final dbFile = File(dbPath);
    await close();
    if (await dbFile.exists()) {
      await dbFile.copy(safetyPath);
    }

    try {
      for (final sidecar in ['$dbPath-wal', '$dbPath-shm']) {
        final f = File(sidecar);
        if (await f.exists()) await f.delete();
      }
      await dbFile.parent.create(recursive: true);
      await dbFile.writeAsBytes(newBytes, flush: true);
      await database; // Re-open & run any needed migrations
      final safetyFile = File(safetyPath);
      if (await safetyFile.exists()) await safetyFile.delete();
    } catch (e) {
      await close();
      final safetyFile = File(safetyPath);
      if (await safetyFile.exists()) {
        await safetyFile.copy(dbPath);
        await safetyFile.delete();
      }
      await database;
      rethrow;
    }
  }

  Future<void> _upgradeToV4(DatabaseExecutor db) async {
    final now = DateTime.now().toIso8601String();

    await db.execute('''
      CREATE TABLE IF NOT EXISTS body_measurement_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER,
        part_key TEXT NOT NULL,
        side TEXT NOT NULL DEFAULT 'none' CHECK (side IN ('left', 'right', 'none')),
        value_cm REAL NOT NULL CHECK (value_cm > 0),
        condition TEXT NOT NULL DEFAULT 'none' CHECK (condition IN ('relaxed', 'flexed', 'none')),
        recorded_at TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_body_meas_part_date ON body_measurement_records (part_key, recorded_at)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_body_meas_session ON body_measurement_records (session_id)',
    );

    // Extend physique_media non-destructively for pose categories & links
    await _addColumnIfMissing(db, 'physique_media', 'pose_category', 'TEXT');
    await _addColumnIfMissing(
      db,
      'physique_media',
      'associated_weight_id',
      'INTEGER',
    );
    await _addColumnIfMissing(
      db,
      'physique_media',
      'associated_measurement_id',
      'INTEGER',
    );
    await _addColumnIfMissing(
      db,
      'physique_media',
      'notes',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(db, 'physique_media', 'recorded_at', 'TEXT');
    await _addColumnIfMissing(db, 'physique_media', 'updated_at', 'TEXT');

    for (final kv in <String, String>{
      'measurement_unit': 'cm',
      'body_weight_unit': 'kg',
      'user_height_cm': '',
      'target_weight_kg': '',
    }.entries) {
      await db.insert('app_settings', {
        'key': kv.key,
        'value': kv.value,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }

    // Non-destructive backfill from legacy body_measurement_logs if records empty
    final existingCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM body_measurement_records'),
    );
    if ((existingCount ?? 0) == 0) {
      final legacyRows = await db.query('body_measurement_logs');
      const legacyColMap = <String, (String partKey, String side)>{
        'neck': ('neck', 'none'),
        'shoulders': ('shoulders', 'none'),
        'chest': ('chest', 'none'),
        'waist': ('waist', 'none'),
        'hips': ('hips', 'none'),
        'left_biceps': ('left_biceps', 'left'),
        'right_biceps': ('right_biceps', 'right'),
        'left_forearm': ('left_forearm', 'left'),
        'right_forearm': ('right_forearm', 'right'),
        'left_thigh': ('left_thigh', 'left'),
        'right_thigh': ('right_thigh', 'right'),
        'left_calf': ('left_calf', 'left'),
        'right_calf': ('right_calf', 'right'),
        'body_fat_pct': ('body_fat_pct', 'none'),
      };

      for (final row in legacyRows) {
        final unit = (row['unit'] as String?) ?? 'cm';
        final logDate = (row['log_date'] as String?) ?? now.substring(0, 10);
        final recordedAt = '${logDate}T12:00:00';
        final notes = (row['notes'] as String?) ?? '';
        final createdAt = (row['created_at'] as String?) ?? now;
        final updatedAt = (row['updated_at'] as String?) ?? now;
        final legacyId = row['id'] as int?;

        for (final entry in legacyColMap.entries) {
          final rawVal = (row[entry.key] as num?)?.toDouble();
          if (rawVal != null && rawVal > 0) {
            final valueCm = (entry.key == 'body_fat_pct' || unit == 'cm')
                ? rawVal
                : rawVal * 2.54;
            await db.insert('body_measurement_records', {
              'session_id': legacyId,
              'part_key': entry.value.$1,
              'side': entry.value.$2,
              'value_cm': valueCm,
              'condition': 'none',
              'recorded_at': recordedAt,
              'notes': notes,
              'created_at': createdAt,
              'updated_at': updatedAt,
            });
          }
        }
      }
    }
  }

  Future<void> _upgradeToV5(DatabaseExecutor db) async {
    await _addColumnIfMissing(
      db,
      'workout_sets',
      'had_support',
      'INTEGER NOT NULL DEFAULT 0',
    );
  }

  Future<void> close() async {
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }
  }
}
