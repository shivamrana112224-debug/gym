import 'package:intl/intl.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/database/database_helper.dart';
import '../models/nutrition_models.dart';

class NutritionPeriodStats {
  const NutritionPeriodStats({
    required this.loggedDaysCount,
    required this.totalDaysInRange,
    required this.totalCalories,
    required this.avgCaloriesPerLoggedDay,
    required this.avgProteinPerLoggedDay,
    required this.avgCarbsPerLoggedDay,
    required this.avgFatsPerLoggedDay,
    required this.avgFiberPerLoggedDay,
    required this.avgWaterMlPerLoggedDay,
    required this.dailySeries,
  });

  final int loggedDaysCount;
  final int totalDaysInRange;
  final double totalCalories;
  final double avgCaloriesPerLoggedDay;
  final double avgProteinPerLoggedDay;
  final double avgCarbsPerLoggedDay;
  final double avgFatsPerLoggedDay;
  final double avgFiberPerLoggedDay;
  final double avgWaterMlPerLoggedDay;
  final List<
    ({
      String date,
      double calories,
      double protein,
      double carbs,
      double fats,
      int waterMl,
    })
  >
  dailySeries;
}

class NutritionRepository {
  NutritionRepository(this._dbHelper);

  final DatabaseHelper _dbHelper;
  Future<Database> get _db => _dbHelper.database;

  // ---------------------------------------------------------------------------
  // Daily Summary
  // ---------------------------------------------------------------------------

  Future<DailyNutritionSummary> getDailySummary(String date) async {
    final db = await _db;
    final goal = await getActiveGoalForDate(date);
    final categories = await getMealCategories();

    final logRows = await db.query(
      'food_logs',
      where: 'log_date = ?',
      whereArgs: [date],
      orderBy: 'id ASC',
    );
    final waterRows = await db.query(
      'water_logs',
      where: 'log_date = ?',
      whereArgs: [date],
      orderBy: 'id DESC',
    );
    final suppRows = await db.query(
      'supplement_logs',
      where: 'log_date = ?',
      whereArgs: [date],
      orderBy: 'id DESC',
    );

    return DailyNutritionSummary(
      date: date,
      goal: goal,
      mealCategories: categories,
      logs: logRows.map(FoodLog.fromMap).toList(),
      waterLogs: waterRows.map(WaterLog.fromMap).toList(),
      supplementLogs: suppRows.map(SupplementLog.fromMap).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Meal Categories CRUD
  // ---------------------------------------------------------------------------

  Future<List<MealCategory>> getMealCategories() async {
    final db = await _db;
    final rows = await db.query('meal_categories', orderBy: 'sort_order ASC');
    return rows.map(MealCategory.fromMap).toList();
  }

  Future<void> addMealCategory(String name) async {
    final db = await _db;
    final maxRows = await db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), 0) AS m FROM meal_categories',
    );
    final nextOrder = (maxRows.first['m'] as int? ?? 0) + 1;
    await db.insert('meal_categories', {
      'name': name.trim(),
      'sort_order': nextOrder,
      'is_default': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> renameMealCategory(int id, String newName) async {
    final db = await _db;
    await db.update(
      'meal_categories',
      {'name': newName.trim()},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteMealCategory(int id) async {
    final db = await _db;
    await db.delete('meal_categories', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Food Library & Custom Food CRUD
  // ---------------------------------------------------------------------------

  Future<List<FoodItem>> searchFoods({
    String query = '',
    String? category,
    bool favoritesOnly = false,
  }) async {
    final db = await _db;
    final whereParts = <String>['is_archived = 0'];
    final args = <Object?>[];

    if (query.trim().isNotEmpty) {
      whereParts.add('(LOWER(name) LIKE ? OR LOWER(brand) LIKE ?)');
      final q = '%${query.trim().toLowerCase()}%';
      args.add(q);
      args.add(q);
    }
    if (category != null && category != 'All') {
      whereParts.add('category = ?');
      args.add(category);
    }
    if (favoritesOnly) {
      whereParts.add('is_favorite = 1');
    }

    final rows = await db.query(
      'foods',
      where: whereParts.join(' AND '),
      whereArgs: args,
      orderBy: 'is_favorite DESC, is_custom DESC, name ASC',
    );
    return rows.map(FoodItem.fromMap).toList();
  }

  Future<List<FoodItem>> getRecentFoods({int limit = 15}) async {
    final db = await _db;
    final rows = await db.rawQuery(
      '''
      SELECT f.* FROM foods f
      INNER JOIN (
        SELECT food_id, MAX(id) AS last_log_id
        FROM food_logs
        WHERE food_id IS NOT NULL
        GROUP BY food_id
      ) recent ON recent.food_id = f.id
      WHERE f.is_archived = 0
      ORDER BY recent.last_log_id DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(FoodItem.fromMap).toList();
  }

  Future<int> createCustomFood(FoodItem food) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    return db.insert('foods', {
      'name': food.name.trim(),
      'brand': food.brand.trim(),
      'category': food.category,
      'prep_type': food.prepType,
      'reference_qty': food.referenceQty,
      'reference_unit': food.referenceUnit,
      'calories': food.calories,
      'protein': food.protein,
      'carbs': food.carbs,
      'fats': food.fats,
      'fiber': food.fiber,
      'sugar': food.sugar,
      'sodium_mg': food.sodiumMg,
      'image_path': food.imagePath,
      'source': food.source,
      'is_custom': 1,
      'is_favorite': food.isFavorite ? 1 : 0,
      'is_archived': 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> updateFood(FoodItem food) async {
    if (food.id == null) return;
    final db = await _db;
    await db.update(
      'foods',
      {
        'name': food.name.trim(),
        'brand': food.brand.trim(),
        'category': food.category,
        'prep_type': food.prepType,
        'reference_qty': food.referenceQty,
        'reference_unit': food.referenceUnit,
        'calories': food.calories,
        'protein': food.protein,
        'carbs': food.carbs,
        'fats': food.fats,
        'fiber': food.fiber,
        'sugar': food.sugar,
        'sodium_mg': food.sodiumMg,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [food.id],
    );
  }

  Future<void> toggleFavoriteFood(int foodId, bool isFavorite) async {
    final db = await _db;
    await db.update(
      'foods',
      {
        'is_favorite': isFavorite ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [foodId],
    );
  }

  Future<void> archiveFood(int foodId) async {
    final db = await _db;
    await db.update(
      'foods',
      {'is_archived': 1, 'updated_at': DateTime.now().toIso8601String()},
      where: 'id = ?',
      whereArgs: [foodId],
    );
  }

  // ---------------------------------------------------------------------------
  // Food Logging (with Nutritional Snapshots)
  // ---------------------------------------------------------------------------

  Future<int> logFoodFromItem({
    required String date,
    required String mealCategoryName,
    int? mealCategoryId,
    required FoodItem food,
    required double quantity,
    required String unit,
    String notes = '',
  }) async {
    final mult = food.multiplierFor(quantity, unit);
    if (mult == null) {
      throw ArgumentError(
        'Cannot convert $unit to ${food.referenceUnit} for ${food.name}.',
      );
    }
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final timeStr = DateFormat('HH:mm').format(DateTime.now());
    return db.insert('food_logs', {
      'log_date': date,
      'meal_category_id': mealCategoryId,
      'meal_category_name': mealCategoryName,
      'food_id': food.id,
      'food_name': food.name,
      'brand': food.brand,
      'quantity': quantity,
      'unit': unit,
      'calories': food.calories * mult,
      'protein': food.protein * mult,
      'carbs': food.carbs * mult,
      'fats': food.fats * mult,
      'fiber': food.fiber * mult,
      'sugar': food.sugar != null ? food.sugar! * mult : null,
      'sodium_mg': food.sodiumMg != null ? food.sodiumMg! * mult : null,
      'log_time': timeStr,
      'notes': notes.trim(),
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> deleteFoodLog(int id) async {
    final db = await _db;
    await db.delete('food_logs', where: 'id = ?', whereArgs: [id]);
  }

  /// Replaces the manual daily macro summary entry for [date] and computes
  /// calories from macros (4 kcal/g protein, 4 kcal/g carbs, 9 kcal/g fats).
  Future<void> saveManualDailyMacros({
    required String date,
    required double protein,
    required double carbs,
    required double fats,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    final calories = (protein * 4) + (carbs * 4) + (fats * 9);
    await db.transaction((txn) async {
      await txn.delete(
        'food_logs',
        where: 'log_date = ? AND meal_category_name = ?',
        whereArgs: [date, 'Daily Intake'],
      );
      if (protein > 0 || carbs > 0 || fats > 0) {
        await txn.insert('food_logs', {
          'log_date': date,
          'meal_category_name': 'Daily Intake',
          'food_name': 'Manual Macro Entry',
          'brand': '',
          'quantity': 1,
          'unit': 'serving',
          'calories': calories,
          'protein': protein,
          'carbs': carbs,
          'fats': fats,
          'fiber': 0,
          'notes': 'Manual daily macro total',
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  Future<int> copyYesterdayDiet(String targetDate) async {
    final targetDt = DateTime.parse(targetDate);
    final yesterdayStr = DateFormat(
      'yyyy-MM-dd',
    ).format(targetDt.subtract(const Duration(days: 1)));
    final db = await _db;
    final yesterdayLogs = await db.query(
      'food_logs',
      where: 'log_date = ?',
      whereArgs: [yesterdayStr],
    );
    if (yesterdayLogs.isEmpty) return 0;

    final now = DateTime.now().toIso8601String();
    var copied = 0;
    await db.transaction((txn) async {
      for (final row in yesterdayLogs) {
        await txn.insert('food_logs', {
          'log_date': targetDate,
          'meal_category_id': row['meal_category_id'],
          'meal_category_name': row['meal_category_name'],
          'food_id': row['food_id'],
          'food_name': row['food_name'],
          'brand': row['brand'],
          'quantity': row['quantity'],
          'unit': row['unit'],
          'calories': row['calories'],
          'protein': row['protein'],
          'carbs': row['carbs'],
          'fats': row['fats'],
          'fiber': row['fiber'],
          'sugar': row['sugar'],
          'sodium_mg': row['sodium_mg'],
          'log_time': row['log_time'],
          'notes': row['notes'],
          'created_at': now,
          'updated_at': now,
        });
        copied++;
      }
    });
    return copied;
  }

  // ---------------------------------------------------------------------------
  // Saved Meals
  // ---------------------------------------------------------------------------

  Future<List<SavedMeal>> getSavedMeals() async {
    final db = await _db;
    final mealRows = await db.query('saved_meals', orderBy: 'id DESC');
    final meals = <SavedMeal>[];
    for (final m in mealRows) {
      final mealId = m['id'] as int;
      final itemRows = await db.rawQuery(
        '''
        SELECT smf.id AS smf_id, smf.quantity, smf.unit, f.*
        FROM saved_meal_foods smf
        INNER JOIN foods f ON f.id = smf.food_id
        WHERE smf.saved_meal_id = ?
        ''',
        [mealId],
      );
      final items = itemRows.map((r) {
        final food = FoodItem.fromMap(r);
        return SavedMealItem(
          id: r['smf_id'] as int,
          savedMealId: mealId,
          food: food,
          quantity: (r['quantity'] as num).toDouble(),
          unit: r['unit'] as String,
        );
      }).toList();
      meals.add(
        SavedMeal(
          id: mealId,
          name: m['name'] as String,
          notes: (m['notes'] as String?) ?? '',
          createdAt: m['created_at'] as String,
          items: items,
        ),
      );
    }
    return meals;
  }

  Future<int> createSavedMeal({
    required String name,
    String notes = '',
    required List<({int foodId, double quantity, String unit})> items,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    late int mealId;
    await db.transaction((txn) async {
      mealId = await txn.insert('saved_meals', {
        'name': name.trim(),
        'notes': notes.trim(),
        'created_at': now,
      });
      for (final item in items) {
        await txn.insert('saved_meal_foods', {
          'saved_meal_id': mealId,
          'food_id': item.foodId,
          'quantity': item.quantity,
          'unit': item.unit,
        });
      }
    });
    return mealId;
  }

  Future<void> logSavedMeal({
    required SavedMeal meal,
    required String date,
    required String mealCategoryName,
  }) async {
    for (final item in meal.items) {
      await logFoodFromItem(
        date: date,
        mealCategoryName: mealCategoryName,
        food: item.food,
        quantity: item.quantity,
        unit: item.unit,
      );
    }
  }

  Future<void> deleteSavedMeal(int id) async {
    final db = await _db;
    await db.delete('saved_meals', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Diet Plans (Planned != Consumed)
  // ---------------------------------------------------------------------------

  Future<List<DietPlan>> getDietPlans() async {
    final db = await _db;
    final rows = await db.query(
      'diet_plans',
      orderBy: 'is_active DESC, id DESC',
    );
    final list = <DietPlan>[];
    for (final r in rows) {
      final planId = r['id'] as int;
      final dayRows = await db.query(
        'diet_plan_days',
        where: 'diet_plan_id = ?',
        whereArgs: [planId],
        orderBy: 'id ASC',
      );
      final days = <DietPlanDay>[];
      for (final d in dayRows) {
        final dayId = d['id'] as int;
        final fRows = await db.rawQuery(
          '''
          SELECT dpf.id AS dpf_id, dpf.meal_category_name, dpf.quantity, dpf.unit, f.*
          FROM diet_plan_foods dpf
          INNER JOIN foods f ON f.id = dpf.food_id
          WHERE dpf.diet_plan_day_id = ?
          ''',
          [dayId],
        );
        final foods = fRows.map((fr) {
          return DietPlanFoodItem(
            id: fr['dpf_id'] as int,
            dietPlanDayId: dayId,
            mealCategoryName: fr['meal_category_name'] as String,
            food: FoodItem.fromMap(fr),
            quantity: (fr['quantity'] as num).toDouble(),
            unit: fr['unit'] as String,
          );
        }).toList();
        days.add(
          DietPlanDay(
            id: dayId,
            dietPlanId: planId,
            dayType: d['day_type'] as String,
            label: d['label'] as String,
            foods: foods,
          ),
        );
      }
      list.add(
        DietPlan(
          id: planId,
          name: r['name'] as String,
          description: (r['description'] as String?) ?? '',
          isActive: (r['is_active'] as int? ?? 0) == 1,
          createdAt: r['created_at'] as String,
          updatedAt: r['updated_at'] as String,
          days: days,
        ),
      );
    }
    return list;
  }

  Future<int> createDietPlan({
    required String name,
    String description = '',
    bool activate = true,
  }) async {
    final db = await _db;
    final now = DateTime.now().toIso8601String();
    late int planId;
    await db.transaction((txn) async {
      if (activate) {
        await txn.update('diet_plans', {'is_active': 0});
      }
      planId = await txn.insert('diet_plans', {
        'name': name.trim(),
        'description': description.trim(),
        'is_active': activate ? 1 : 0,
        'created_at': now,
        'updated_at': now,
      });
      await txn.insert('diet_plan_days', {
        'diet_plan_id': planId,
        'day_type': 'workout_day',
        'label': 'Workout Day Diet',
      });
      await txn.insert('diet_plan_days', {
        'diet_plan_id': planId,
        'day_type': 'rest_day',
        'label': 'Rest Day Diet',
      });
    });
    return planId;
  }

  Future<void> activateDietPlan(int planId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update('diet_plans', {'is_active': 0});
      await txn.update(
        'diet_plans',
        {'is_active': 1, 'updated_at': DateTime.now().toIso8601String()},
        where: 'id = ?',
        whereArgs: [planId],
      );
    });
  }

  Future<void> addFoodToDietPlanDay({
    required int dietPlanDayId,
    required String mealCategoryName,
    required int foodId,
    required double quantity,
    required String unit,
  }) async {
    final db = await _db;
    await db.insert('diet_plan_foods', {
      'diet_plan_day_id': dietPlanDayId,
      'meal_category_name': mealCategoryName,
      'food_id': foodId,
      'quantity': quantity,
      'unit': unit,
    });
  }

  Future<void> removeFoodFromDietPlan(int dietPlanFoodId) async {
    final db = await _db;
    await db.delete(
      'diet_plan_foods',
      where: 'id = ?',
      whereArgs: [dietPlanFoodId],
    );
  }

  Future<void> logPlannedDayToDate(DietPlanDay day, String date) async {
    for (final item in day.foods) {
      await logFoodFromItem(
        date: date,
        mealCategoryName: item.mealCategoryName,
        food: item.food,
        quantity: item.quantity,
        unit: item.unit,
      );
    }
  }

  Future<void> deleteDietPlan(int id) async {
    final db = await _db;
    await db.delete('diet_plans', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Nutrition Goals (Versioned by Effective Date)
  // ---------------------------------------------------------------------------

  Future<NutritionGoal> getActiveGoalForDate(String date) async {
    final db = await _db;
    final rows = await db.query(
      'nutrition_goals',
      where: 'effective_date <= ?',
      whereArgs: [date],
      orderBy: 'effective_date DESC, id DESC',
      limit: 1,
    );
    if (rows.isNotEmpty) return NutritionGoal.fromMap(rows.first);
    final any = await db.query('nutrition_goals', limit: 1);
    if (any.isNotEmpty) return NutritionGoal.fromMap(any.first);
    return NutritionGoal(
      goalType: 'muscle_gain',
      caloriesTarget: 2500,
      proteinTarget: 150,
      carbsTarget: 300,
      fatsTarget: 75,
      fiberTarget: 30,
      waterMlTarget: 3000,
      effectiveDate: date,
      createdAt: DateTime.now().toIso8601String(),
    );
  }

  Future<void> saveNutritionGoal(NutritionGoal goal) async {
    final db = await _db;
    await db.insert('nutrition_goals', {
      'goal_type': goal.goalType,
      'calories_target': goal.caloriesTarget,
      'protein_target': goal.proteinTarget,
      'carbs_target': goal.carbsTarget,
      'fats_target': goal.fatsTarget,
      'fiber_target': goal.fiberTarget,
      'water_ml_target': goal.waterMlTarget,
      'effective_date': goal.effectiveDate,
      'is_estimated': goal.isEstimated ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  // ---------------------------------------------------------------------------
  // Water & Supplements
  // ---------------------------------------------------------------------------

  Future<void> addWater(String date, int amountMl) async {
    final db = await _db;
    await db.insert('water_logs', {
      'log_date': date,
      'amount_ml': amountMl,
      'log_time': DateFormat('HH:mm').format(DateTime.now()),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteWaterLog(int id) async {
    final db = await _db;
    await db.delete('water_logs', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Supplement>> getSupplements() async {
    final db = await _db;
    final rows = await db.query(
      'supplements',
      where: 'is_archived = 0',
      orderBy: 'id ASC',
    );
    return rows.map(Supplement.fromMap).toList();
  }

  Future<int> createSupplement({
    required String name,
    double defaultQty = 1,
    String defaultUnit = 'serving',
  }) async {
    final db = await _db;
    return db.insert('supplements', {
      'name': name.trim(),
      'default_qty': defaultQty,
      'default_unit': defaultUnit,
      'notes': '',
      'is_archived': 0,
    });
  }

  Future<void> logSupplement({
    int? supplementId,
    required String name,
    required double quantity,
    required String unit,
    required String date,
    String notes = '',
  }) async {
    final db = await _db;
    await db.insert('supplement_logs', {
      'supplement_id': supplementId,
      'supplement_name': name.trim(),
      'quantity': quantity,
      'unit': unit,
      'log_date': date,
      'log_time': DateFormat('HH:mm').format(DateTime.now()),
      'is_completed': 1,
      'notes': notes.trim(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> deleteSupplementLog(int id) async {
    final db = await _db;
    await db.delete('supplement_logs', where: 'id = ?', whereArgs: [id]);
  }

  // ---------------------------------------------------------------------------
  // Nutrition Analytics (Distinguishes Logged vs Unlogged Days)
  // ---------------------------------------------------------------------------

  Future<NutritionPeriodStats> getPeriodStats(
    DateTime start,
    DateTime end,
  ) async {
    final db = await _db;
    final startStr = DateFormat('yyyy-MM-dd').format(start);
    final endStr = DateFormat('yyyy-MM-dd').format(end);

    final foodAgg = await db.rawQuery(
      '''
      SELECT log_date,
             SUM(calories) AS cal,
             SUM(protein) AS pro,
             SUM(carbs) AS carb,
             SUM(fats) AS fat,
             SUM(fiber) AS fib
      FROM food_logs
      WHERE log_date >= ? AND log_date <= ?
      GROUP BY log_date
      ORDER BY log_date ASC
      ''',
      [startStr, endStr],
    );

    final waterAgg = await db.rawQuery(
      '''
      SELECT log_date, SUM(amount_ml) AS wml
      FROM water_logs
      WHERE log_date >= ? AND log_date <= ?
      GROUP BY log_date
      ''',
      [startStr, endStr],
    );
    final waterMap = <String, int>{
      for (final r in waterAgg)
        r['log_date'] as String: (r['wml'] as num?)?.toInt() ?? 0,
    };

    var totalCal = 0.0;
    var totalPro = 0.0;
    var totalCarb = 0.0;
    var totalFat = 0.0;
    var totalFib = 0.0;
    var totalWaterForLogged = 0;

    final series =
        <
          ({
            String date,
            double calories,
            double protein,
            double carbs,
            double fats,
            int waterMl,
          })
        >[];

    for (final r in foodAgg) {
      final d = r['log_date'] as String;
      final cal = (r['cal'] as num?)?.toDouble() ?? 0;
      final pro = (r['pro'] as num?)?.toDouble() ?? 0;
      final carb = (r['carb'] as num?)?.toDouble() ?? 0;
      final fat = (r['fat'] as num?)?.toDouble() ?? 0;
      final fib = (r['fib'] as num?)?.toDouble() ?? 0;
      final w = waterMap[d] ?? 0;

      totalCal += cal;
      totalPro += pro;
      totalCarb += carb;
      totalFat += fat;
      totalFib += fib;
      totalWaterForLogged += w;
      series.add((
        date: d,
        calories: cal,
        protein: pro,
        carbs: carb,
        fats: fat,
        waterMl: w,
      ));
    }

    final loggedCount = foodAgg.length;
    final totalDays = end.difference(start).inDays.abs() + 1;

    return NutritionPeriodStats(
      loggedDaysCount: loggedCount,
      totalDaysInRange: totalDays,
      totalCalories: totalCal,
      avgCaloriesPerLoggedDay: loggedCount > 0 ? totalCal / loggedCount : 0,
      avgProteinPerLoggedDay: loggedCount > 0 ? totalPro / loggedCount : 0,
      avgCarbsPerLoggedDay: loggedCount > 0 ? totalCarb / loggedCount : 0,
      avgFatsPerLoggedDay: loggedCount > 0 ? totalFat / loggedCount : 0,
      avgFiberPerLoggedDay: loggedCount > 0 ? totalFib / loggedCount : 0,
      avgWaterMlPerLoggedDay: loggedCount > 0
          ? totalWaterForLogged / loggedCount
          : 0,
      dailySeries: series,
    );
  }
}
