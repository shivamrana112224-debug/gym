import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/models/nutrition_models.dart';

class FoodLibraryScreen extends ConsumerStatefulWidget {
  const FoodLibraryScreen({
    super.key,
    required this.logDate,
    required this.mealCategoryName,
    this.mealCategoryId,
    this.selectionOnly = false,
  });

  final String logDate;
  final String mealCategoryName;
  final int? mealCategoryId;
  final bool selectionOnly;

  @override
  ConsumerState<FoodLibraryScreen> createState() => _FoodLibraryScreenState();
}

class _FoodLibraryScreenState extends ConsumerState<FoodLibraryScreen> {
  String _query = '';
  int _tab = 0; // 0 = All, 1 = Favorites, 2 = Recent
  List<FoodItem> _foods = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repo = ref.read(nutritionRepositoryProvider);
    final list = _tab == 2
        ? await repo.getRecentFoods()
        : await repo.searchFoods(query: _query, favoritesOnly: _tab == 1);
    if (mounted) {
      setState(() {
        _foods = list;
        _loading = false;
      });
    }
  }

  Future<void> _pickQuantityAndLog(FoodItem food) async {
    final qtyCtrl = TextEditingController(
      text: food.referenceQty == food.referenceQty.roundToDouble()
          ? food.referenceQty.toStringAsFixed(0)
          : food.referenceQty.toStringAsFixed(1),
    );
    var unit = food.referenceUnit;

    final result = await showModalBottomSheet<({double qty, String unit})>(
      context: context,
      backgroundColor: AppColors.cardBackground,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
          final mult = food.multiplierFor(qty, unit) ?? 0;
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${food.prepType.toUpperCase()} · Ref: ${food.referenceQty.toStringAsFixed(0)} ${food.referenceUnit} · ${food.source}',
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Quantity',
                          ),
                          onChanged: (_) => setS(() {}),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: unit,
                          dropdownColor: AppColors.cardBackground,
                          decoration: const InputDecoration(labelText: 'Unit'),
                          items: food.compatibleUnits
                              .map(
                                (u) =>
                                    DropdownMenuItem(value: u, child: Text(u)),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setS(() => unit = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.secondaryBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _macroCol(
                          'Calories',
                          '${(food.calories * mult).round()} kcal',
                          AppColors.primaryOrange,
                        ),
                        _macroCol(
                          'Protein',
                          '${(food.protein * mult).toStringAsFixed(1)} g',
                          AppColors.protein,
                        ),
                        _macroCol(
                          'Carbs',
                          '${(food.carbs * mult).toStringAsFixed(1)} g',
                          AppColors.carbs,
                        ),
                        _macroCol(
                          'Fats',
                          '${(food.fats * mult).toStringAsFixed(1)} g',
                          AppColors.fats,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: qty > 0
                          ? () => Navigator.pop(ctx, (qty: qty, unit: unit))
                          : null,
                      child: Text(
                        widget.selectionOnly
                            ? 'Select Food'
                            : 'Add to ${widget.mealCategoryName}',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (result == null) return;
    if (widget.selectionOnly) {
      if (mounted) {
        Navigator.pop(context, (
          food: food,
          quantity: result.qty,
          unit: result.unit,
        ));
      }
      return;
    }

    await ref
        .read(nutritionRepositoryProvider)
        .logFoodFromItem(
          date: widget.logDate,
          mealCategoryName: widget.mealCategoryName,
          mealCategoryId: widget.mealCategoryId,
          food: food,
          quantity: result.qty,
          unit: result.unit,
        );
    ref.read(nutritionDataVersionProvider.notifier).state++;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logged ${food.name} to ${widget.mealCategoryName}.'),
        ),
      );
      Navigator.pop(context, true);
    }
  }

  Widget _macroCol(String label, String val, Color color) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(
          val,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  Future<void> _openCustomFoodEditor([FoodItem? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final brandCtrl = TextEditingController(text: existing?.brand ?? '');
    final refQtyCtrl = TextEditingController(
      text: existing?.referenceQty.toStringAsFixed(0) ?? '100',
    );
    final calCtrl = TextEditingController(
      text: existing?.calories.toStringAsFixed(0) ?? '',
    );
    final proCtrl = TextEditingController(
      text: existing?.protein.toStringAsFixed(1) ?? '',
    );
    final carbCtrl = TextEditingController(
      text: existing?.carbs.toStringAsFixed(1) ?? '',
    );
    final fatCtrl = TextEditingController(
      text: existing?.fats.toStringAsFixed(1) ?? '',
    );
    final fibCtrl = TextEditingController(
      text: existing?.fiber.toStringAsFixed(1) ?? '0',
    );
    var unit = existing?.referenceUnit ?? 'g';
    var prep = existing?.prepType ?? 'packaged';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(existing == null ? 'Create Custom Food' : 'Edit Food'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Food Name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: brandCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Brand (optional)',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: refQtyCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(labelText: 'Ref Qty'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: unit,
                        dropdownColor: AppColors.cardBackground,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: const ['g', 'ml', 'piece', 'serving', 'scoop']
                            .map(
                              (u) => DropdownMenuItem(value: u, child: Text(u)),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setS(() => unit = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: prep,
                  dropdownColor: AppColors.cardBackground,
                  decoration: const InputDecoration(labelText: 'Preparation'),
                  items: const ['raw', 'dry', 'cooked', 'packaged']
                      .map((p) => DropdownMenuItem(value: p, child: Text(p)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setS(() => prep = v);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: calCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Calories',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: proCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Protein (g)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: carbCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Carbs (g)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fatCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Fats (g)',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: fibCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Fiber (g)'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;

    final now = DateTime.now().toIso8601String();
    final item = FoodItem(
      id: existing?.id,
      name: nameCtrl.text.trim(),
      brand: brandCtrl.text.trim(),
      category: 'Custom',
      prepType: prep,
      referenceQty: double.tryParse(refQtyCtrl.text.trim()) ?? 100,
      referenceUnit: unit,
      calories: double.tryParse(calCtrl.text.trim()) ?? 0,
      protein: double.tryParse(proCtrl.text.trim()) ?? 0,
      carbs: double.tryParse(carbCtrl.text.trim()) ?? 0,
      fats: double.tryParse(fatCtrl.text.trim()) ?? 0,
      fiber: double.tryParse(fibCtrl.text.trim()) ?? 0,
      source: 'User Label',
      isCustom: true,
      isFavorite: existing?.isFavorite ?? false,
      createdAt: existing?.createdAt ?? now,
      updatedAt: now,
    );

    final repo = ref.read(nutritionRepositoryProvider);
    if (existing == null) {
      await repo.createCustomFood(item);
    } else {
      await repo.updateFood(item);
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.selectionOnly
              ? 'Select Food'
              : 'Add to ${widget.mealCategoryName}',
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryOrange,
        foregroundColor: Colors.white,
        onPressed: () => _openCustomFoodEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Custom Food'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Search 100+ foods (besan, oats, paneer, whey...)',
                  prefixIcon: Icon(
                    Icons.search,
                    color: AppColors.secondaryText,
                  ),
                ),
                onChanged: (v) {
                  _query = v;
                  _load();
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All Foods'),
                    selected: _tab == 0,
                    selectedColor: AppColors.primaryOrange,
                    onSelected: (_) {
                      _tab = 0;
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Favorites'),
                    selected: _tab == 1,
                    selectedColor: AppColors.primaryOrange,
                    onSelected: (_) {
                      _tab = 1;
                      _load();
                    },
                  ),
                  const SizedBox(width: 8),
                  ChoiceChip(
                    label: const Text('Recent'),
                    selected: _tab == 2,
                    selectedColor: AppColors.primaryOrange,
                    onSelected: (_) {
                      _tab = 2;
                      _load();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _foods.isEmpty
                  ? const Center(
                      child: Text(
                        'No matching foods found.',
                        style: TextStyle(color: AppColors.secondaryText),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                      itemCount: _foods.length,
                      itemBuilder: (context, i) {
                        final f = _foods[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          decoration: BoxDecoration(
                            color: AppColors.cardBackground,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: ListTile(
                            onTap: () => _pickQuantityAndLog(f),
                            title: Text(
                              f.name,
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${f.calories.round()} kcal · P ${f.protein.toStringAsFixed(1)}g · C ${f.carbs.toStringAsFixed(1)}g · F ${f.fats.toStringAsFixed(1)}g  (${f.referenceQty.toStringAsFixed(0)} ${f.referenceUnit})',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    f.isFavorite
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    color: f.isFavorite
                                        ? AppColors.warningAmber
                                        : AppColors.secondaryText,
                                    size: 20,
                                  ),
                                  onPressed: () async {
                                    await ref
                                        .read(nutritionRepositoryProvider)
                                        .toggleFavoriteFood(
                                          f.id!,
                                          !f.isFavorite,
                                        );
                                    _load();
                                  },
                                ),
                                if (f.isCustom)
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 18,
                                      color: AppColors.secondaryText,
                                    ),
                                    onPressed: () => _openCustomFoodEditor(f),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
