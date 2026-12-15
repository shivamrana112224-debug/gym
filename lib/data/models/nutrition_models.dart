class FoodItem {
  const FoodItem({
    this.id,
    required this.name,
    this.brand = '',
    this.category = 'General',
    this.prepType = 'raw',
    required this.referenceQty,
    required this.referenceUnit,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    this.fiber = 0,
    this.sugar,
    this.sodiumMg,
    this.imagePath,
    this.source = 'User',
    this.isCustom = false,
    this.isFavorite = false,
    this.isArchived = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final String brand;
  final String category;
  final String prepType; // raw | dry | cooked | packaged
  final double referenceQty;
  final String referenceUnit; // g | kg | ml | l | piece | serving | scoop
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double fiber;
  final double? sugar;
  final double? sodiumMg;
  final String? imagePath;
  final String source;
  final bool isCustom;
  final bool isFavorite;
  final bool isArchived;
  final String createdAt;
  final String updatedAt;

  /// Converts [quantity] in [unit] to the equivalent multiple of [referenceQty].
  /// Returns null if the units are incompatible (e.g. g vs ml).
  double? multiplierFor(double quantity, String unit) {
    final u = unit.toLowerCase();
    final ref = referenceUnit.toLowerCase();
    if (u == ref) return quantity / referenceQty;
    if (u == 'kg' && ref == 'g') return (quantity * 1000) / referenceQty;
    if (u == 'g' && ref == 'kg') return (quantity / 1000) / referenceQty;
    if (u == 'l' && ref == 'ml') return (quantity * 1000) / referenceQty;
    if (u == 'ml' && ref == 'l') return (quantity / 1000) / referenceQty;
    return null;
  }

  List<String> get compatibleUnits {
    switch (referenceUnit.toLowerCase()) {
      case 'g':
      case 'kg':
        return const ['g', 'kg'];
      case 'ml':
      case 'l':
        return const ['ml', 'l'];
      default:
        return [referenceUnit];
    }
  }

  factory FoodItem.fromMap(Map<String, Object?> map) {
    return FoodItem(
      id: map['id'] as int?,
      name: map['name'] as String,
      brand: (map['brand'] as String?) ?? '',
      category: (map['category'] as String?) ?? 'General',
      prepType: (map['prep_type'] as String?) ?? 'raw',
      referenceQty: (map['reference_qty'] as num).toDouble(),
      referenceUnit: map['reference_unit'] as String,
      calories: (map['calories'] as num).toDouble(),
      protein: (map['protein'] as num).toDouble(),
      carbs: (map['carbs'] as num).toDouble(),
      fats: (map['fats'] as num).toDouble(),
      fiber: (map['fiber'] as num?)?.toDouble() ?? 0,
      sugar: (map['sugar'] as num?)?.toDouble(),
      sodiumMg: (map['sodium_mg'] as num?)?.toDouble(),
      imagePath: map['image_path'] as String?,
      source: (map['source'] as String?) ?? 'User',
      isCustom: (map['is_custom'] as int? ?? 0) == 1,
      isFavorite: (map['is_favorite'] as int? ?? 0) == 1,
      isArchived: (map['is_archived'] as int? ?? 0) == 1,
      createdAt: map['created_at'] as String,
      updatedAt: map['updated_at'] as String,
    );
  }
}

class MealCategory {
  const MealCategory({
    required this.id,
    required this.name,
    required this.sortOrder,
    required this.isDefault,
  });

  final int id;
  final String name;
  final int sortOrder;
  final bool isDefault;

  factory MealCategory.fromMap(Map<String, Object?> map) => MealCategory(
    id: map['id'] as int,
    name: map['name'] as String,
    sortOrder: map['sort_order'] as int,
    isDefault: (map['is_default'] as int? ?? 0) == 1,
  );
}

class FoodLog {
  const FoodLog({
    this.id,
    required this.logDate,
    this.mealCategoryId,
    required this.mealCategoryName,
    this.foodId,
    required this.foodName,
    this.brand = '',
    required this.quantity,
    required this.unit,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fats,
    this.fiber = 0,
    this.sugar,
    this.sodiumMg,
    this.logTime,
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String logDate;
  final int? mealCategoryId;
  final String mealCategoryName;
  final int? foodId;
  final String foodName;
  final String brand;
  final double quantity;
  final String unit;
  final double calories;
  final double protein;
  final double carbs;
  final double fats;
  final double fiber;
  final double? sugar;
  final double? sodiumMg;
  final String? logTime;
  final String notes;
  final String createdAt;
  final String updatedAt;

  factory FoodLog.fromMap(Map<String, Object?> map) => FoodLog(
    id: map['id'] as int?,
    logDate: map['log_date'] as String,
    mealCategoryId: map['meal_category_id'] as int?,
    mealCategoryName: map['meal_category_name'] as String,
    foodId: map['food_id'] as int?,
    foodName: map['food_name'] as String,
    brand: (map['brand'] as String?) ?? '',
    quantity: (map['quantity'] as num).toDouble(),
    unit: map['unit'] as String,
    calories: (map['calories'] as num).toDouble(),
    protein: (map['protein'] as num).toDouble(),
    carbs: (map['carbs'] as num).toDouble(),
    fats: (map['fats'] as num).toDouble(),
    fiber: (map['fiber'] as num?)?.toDouble() ?? 0,
    sugar: (map['sugar'] as num?)?.toDouble(),
    sodiumMg: (map['sodium_mg'] as num?)?.toDouble(),
    logTime: map['log_time'] as String?,
    notes: (map['notes'] as String?) ?? '',
    createdAt: map['created_at'] as String,
    updatedAt: map['updated_at'] as String,
  );
}

class NutritionGoal {
  const NutritionGoal({
    this.id,
    required this.goalType,
    required this.caloriesTarget,
    required this.proteinTarget,
    required this.carbsTarget,
    required this.fatsTarget,
    required this.fiberTarget,
    required this.waterMlTarget,
    required this.effectiveDate,
    this.isEstimated = false,
    required this.createdAt,
  });

  final int? id;
  final String
  goalType; // muscle_gain | fat_loss | maintenance | recomp | custom
  final double caloriesTarget;
  final double proteinTarget;
  final double carbsTarget;
  final double fatsTarget;
  final double fiberTarget;
  final int waterMlTarget;
  final String effectiveDate;
  final bool isEstimated;
  final String createdAt;

  factory NutritionGoal.fromMap(Map<String, Object?> map) => NutritionGoal(
    id: map['id'] as int?,
    goalType: (map['goal_type'] as String?) ?? 'muscle_gain',
    caloriesTarget: (map['calories_target'] as num).toDouble(),
    proteinTarget: (map['protein_target'] as num).toDouble(),
    carbsTarget: (map['carbs_target'] as num).toDouble(),
    fatsTarget: (map['fats_target'] as num).toDouble(),
    fiberTarget: (map['fiber_target'] as num?)?.toDouble() ?? 30,
    waterMlTarget: (map['water_ml_target'] as int?) ?? 3000,
    effectiveDate: map['effective_date'] as String,
    isEstimated: (map['is_estimated'] as int? ?? 0) == 1,
    createdAt: map['created_at'] as String,
  );
}

class WaterLog {
  const WaterLog({
    this.id,
    required this.logDate,
    required this.amountMl,
    this.logTime,
    required this.createdAt,
  });

  final int? id;
  final String logDate;
  final int amountMl;
  final String? logTime;
  final String createdAt;

  factory WaterLog.fromMap(Map<String, Object?> map) => WaterLog(
    id: map['id'] as int?,
    logDate: map['log_date'] as String,
    amountMl: map['amount_ml'] as int,
    logTime: map['log_time'] as String?,
    createdAt: map['created_at'] as String,
  );
}

class Supplement {
  const Supplement({
    this.id,
    required this.name,
    this.defaultQty = 1,
    this.defaultUnit = 'serving',
    this.notes = '',
    this.isArchived = false,
  });

  final int? id;
  final String name;
  final double defaultQty;
  final String defaultUnit;
  final String notes;
  final bool isArchived;

  factory Supplement.fromMap(Map<String, Object?> map) => Supplement(
    id: map['id'] as int?,
    name: map['name'] as String,
    defaultQty: (map['default_qty'] as num?)?.toDouble() ?? 1,
    defaultUnit: (map['default_unit'] as String?) ?? 'serving',
    notes: (map['notes'] as String?) ?? '',
    isArchived: (map['is_archived'] as int? ?? 0) == 1,
  );
}

class SupplementLog {
  const SupplementLog({
    this.id,
    this.supplementId,
    required this.supplementName,
    required this.quantity,
    required this.unit,
    required this.logDate,
    this.logTime,
    this.isCompleted = true,
    this.notes = '',
    required this.createdAt,
  });

  final int? id;
  final int? supplementId;
  final String supplementName;
  final double quantity;
  final String unit;
  final String logDate;
  final String? logTime;
  final bool isCompleted;
  final String notes;
  final String createdAt;

  factory SupplementLog.fromMap(Map<String, Object?> map) => SupplementLog(
    id: map['id'] as int?,
    supplementId: map['supplement_id'] as int?,
    supplementName: map['supplement_name'] as String,
    quantity: (map['quantity'] as num).toDouble(),
    unit: map['unit'] as String,
    logDate: map['log_date'] as String,
    logTime: map['log_time'] as String?,
    isCompleted: (map['is_completed'] as int? ?? 1) == 1,
    notes: (map['notes'] as String?) ?? '',
    createdAt: map['created_at'] as String,
  );
}

class SavedMealItem {
  const SavedMealItem({
    this.id,
    required this.savedMealId,
    required this.food,
    required this.quantity,
    required this.unit,
  });

  final int? id;
  final int savedMealId;
  final FoodItem food;
  final double quantity;
  final String unit;

  double get calories =>
      food.calories * (food.multiplierFor(quantity, unit) ?? 1);
  double get protein =>
      food.protein * (food.multiplierFor(quantity, unit) ?? 1);
  double get carbs => food.carbs * (food.multiplierFor(quantity, unit) ?? 1);
  double get fats => food.fats * (food.multiplierFor(quantity, unit) ?? 1);
}

class SavedMeal {
  const SavedMeal({
    required this.id,
    required this.name,
    this.notes = '',
    required this.createdAt,
    this.items = const [],
  });

  final int id;
  final String name;
  final String notes;
  final String createdAt;
  final List<SavedMealItem> items;

  double get totalCalories => items.fold(0, (s, i) => s + i.calories);
  double get totalProtein => items.fold(0, (s, i) => s + i.protein);
  double get totalCarbs => items.fold(0, (s, i) => s + i.carbs);
  double get totalFats => items.fold(0, (s, i) => s + i.fats);
}

class DietPlan {
  const DietPlan({
    required this.id,
    required this.name,
    this.description = '',
    this.isActive = false,
    required this.createdAt,
    required this.updatedAt,
    this.days = const [],
  });

  final int id;
  final String name;
  final String description;
  final bool isActive;
  final String createdAt;
  final String updatedAt;
  final List<DietPlanDay> days;
}

class DietPlanDay {
  const DietPlanDay({
    required this.id,
    required this.dietPlanId,
    required this.dayType,
    required this.label,
    this.foods = const [],
  });

  final int id;
  final int dietPlanId;
  final String dayType;
  final String label;
  final List<DietPlanFoodItem> foods;

  double get plannedCalories => foods.fold(0, (s, f) => s + f.calories);
  double get plannedProtein => foods.fold(0, (s, f) => s + f.protein);
  double get plannedCarbs => foods.fold(0, (s, f) => s + f.carbs);
  double get plannedFats => foods.fold(0, (s, f) => s + f.fats);
}

class DietPlanFoodItem {
  const DietPlanFoodItem({
    required this.id,
    required this.dietPlanDayId,
    required this.mealCategoryName,
    required this.food,
    required this.quantity,
    required this.unit,
  });

  final int id;
  final int dietPlanDayId;
  final String mealCategoryName;
  final FoodItem food;
  final double quantity;
  final String unit;

  double get calories =>
      food.calories * (food.multiplierFor(quantity, unit) ?? 1);
  double get protein =>
      food.protein * (food.multiplierFor(quantity, unit) ?? 1);
  double get carbs => food.carbs * (food.multiplierFor(quantity, unit) ?? 1);
  double get fats => food.fats * (food.multiplierFor(quantity, unit) ?? 1);
}

class DailyNutritionSummary {
  const DailyNutritionSummary({
    required this.date,
    required this.goal,
    required this.mealCategories,
    required this.logs,
    required this.waterLogs,
    required this.supplementLogs,
  });

  final String date;
  final NutritionGoal goal;
  final List<MealCategory> mealCategories;
  final List<FoodLog> logs;
  final List<WaterLog> waterLogs;
  final List<SupplementLog> supplementLogs;

  double get totalCalories => logs.fold(0, (s, l) => s + l.calories);
  double get totalProtein => logs.fold(0, (s, l) => s + l.protein);
  double get totalCarbs => logs.fold(0, (s, l) => s + l.carbs);
  double get totalFats => logs.fold(0, (s, l) => s + l.fats);
  double get totalFiber => logs.fold(0, (s, l) => s + l.fiber);
  int get totalWaterMl => waterLogs.fold(0, (s, w) => s + w.amountMl);
}
