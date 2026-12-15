import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/body_progress_repository.dart';

class BodyWeightView extends ConsumerStatefulWidget {
  const BodyWeightView({super.key});

  @override
  ConsumerState<BodyWeightView> createState() => _BodyWeightViewState();
}

class _BodyWeightViewState extends ConsumerState<BodyWeightView> {
  bool _showLbs = false;

  double _disp(double kg) => _showLbs ? kg * 2.20462 : kg;
  String get _unitLabel => _showLbs ? 'lb' : 'kg';

  Future<void> _addOrEditWeight([BodyWeightLog? existing]) async {
    var date = existing != null
        ? (DateTime.tryParse(existing.logDate) ?? DateTime.now())
        : DateTime.now();
    final ctrl = TextEditingController(
      text: existing != null ? _disp(existing.weightKg).toStringAsFixed(1) : '',
    );
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(
            existing == null ? 'Log Body Weight' : 'Edit Body Weight',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(DateFormat('MMM d, yyyy').format(date)),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (picked != null) setS(() => date = picked);
                      },
                      child: const Text('Change Date'),
                    ),
                  ],
                ),
                TextField(
                  controller: ctrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Weight ($_unitLabel)',
                    hintText: 'e.g. 72.5',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                  ),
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
    if (ok != true) return;
    final val = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
    if (val == null || val <= 0) return;
    final kg = _showLbs ? val / 2.20462 : val;
    final now = DateTime.now().toIso8601String();
    await ref
        .read(bodyProgressRepositoryProvider)
        .saveWeightLog(
          BodyWeightLog(
            id: existing?.id,
            logDate: DateFormat('yyyy-MM-dd').format(date),
            weightKg: kg,
            notes: notesCtrl.text.trim(),
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
    ref.read(bodyDataVersionProvider.notifier).state++;
  }

  Future<void> _setTargetWeight(double? currentTargetKg) async {
    final ctrl = TextEditingController(
      text: currentTargetKg != null
          ? _disp(currentTargetKg).toStringAsFixed(1)
          : '',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Target Body Weight'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'Target ($_unitLabel)'),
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
    );
    if (ok != true) return;
    final val = double.tryParse(ctrl.text.trim().replaceAll(',', '.'));
    if (val == null || val <= 0) return;
    final kg = _showLbs ? val / 2.20462 : val;
    await ref
        .read(databaseHelperProvider)
        .setSetting('target_weight_kg', kg.toStringAsFixed(2));
    ref.read(bodyDataVersionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(bodyWeightLogsProvider);
    final targetKg = ref.watch(targetWeightKgProvider).valueOrNull;

    return logsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (logs) {
        final chronological = logs.reversed.toList();
        final starting = chronological.isNotEmpty
            ? chronological.first.weightKg
            : null;
        final latest = logs.isNotEmpty ? logs.first.weightKg : null;
        final totalChange = (starting != null && latest != null)
            ? latest - starting
            : null;
        final weeklyAvgs = ref
            .read(bodyProgressRepositoryProvider)
            .computeWeeklyAverages(logs);

        return ListView(
          key: const PageStorageKey('body_weight_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _addOrEditWeight(),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Log Weight'),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _setTargetWeight(targetKg),
                  child: Text(
                    targetKg != null
                        ? 'Target: ${_disp(targetKg).toStringAsFixed(1)} $_unitLabel'
                        : 'Set Target',
                  ),
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: Text(_unitLabel),
                  selected: true,
                  onSelected: (_) => setState(() => _showLbs = !_showLbs),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _statBox(
                    'Starting',
                    starting != null
                        ? '${_disp(starting).toStringAsFixed(1)} $_unitLabel'
                        : '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statBox(
                    'Latest',
                    latest != null
                        ? '${_disp(latest).toStringAsFixed(1)} $_unitLabel'
                        : '—',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _statBox(
                    'Change',
                    totalChange != null
                        ? '${totalChange >= 0 ? '+' : ''}${_disp(totalChange).toStringAsFixed(1)} $_unitLabel'
                        : '—',
                    accent: AppColors.primaryOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (chronological.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'No body weight logs yet. Tap "Log Weight" to track daily or weekly weight progression.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              )
            else ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Weight Progression',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 180,
                      child: LineChart(
                        LineChartData(
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            getDrawingHorizontalLine: (_) => const FlLine(
                              color: AppColors.border,
                              strokeWidth: 1,
                            ),
                          ),
                          borderData: FlBorderData(show: false),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 38,
                                getTitlesWidget: (v, _) => Text(
                                  v.toStringAsFixed(0),
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 10,
                                  ),
                                ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                interval: (chronological.length / 4)
                                    .ceilToDouble()
                                    .clamp(1, 99),
                                getTitlesWidget: (v, _) {
                                  final idx = v.toInt();
                                  if (idx < 0 || idx >= chronological.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Text(
                                    chronological[idx].logDate.substring(5),
                                    style: const TextStyle(
                                      color: AppColors.secondaryText,
                                      fontSize: 10,
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              spots: [
                                for (var i = 0; i < chronological.length; i++)
                                  FlSpot(
                                    i.toDouble(),
                                    _disp(chronological[i].weightKg),
                                  ),
                              ],
                              isCurved: chronological.length > 2,
                              color: AppColors.primaryOrange,
                              barWidth: 3,
                              dotData: const FlDotData(show: true),
                              belowBarData: BarAreaData(
                                show: true,
                                color: AppColors.primaryOrange.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (weeklyAvgs.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Weekly Averages',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...weeklyAvgs.take(8).map((w) {
                        final ch = w.changeKg;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Week of ${w.weekLabel}',
                                style: const TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                              Row(
                                children: [
                                  Text(
                                    '${_disp(w.avgKg).toStringAsFixed(1)} $_unitLabel',
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (ch != null)
                                    Padding(
                                      padding: const EdgeInsets.only(left: 8),
                                      child: Text(
                                        '${ch >= 0 ? '+' : ''}${_disp(ch).toStringAsFixed(1)}',
                                        style: TextStyle(
                                          color: ch >= 0
                                              ? AppColors.primaryOrange
                                              : AppColors.success,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ...logs.map(
                (l) => Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: ListTile(
                    onTap: () => _addOrEditWeight(l),
                    title: Text(
                      '${_disp(l.weightKg).toStringAsFixed(1)} $_unitLabel',
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      l.notes.isNotEmpty
                          ? '${l.logDate} · ${l.notes}'
                          : l.logDate,
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                    trailing: IconButton(
                      icon: const Icon(
                        Icons.delete_outline,
                        color: AppColors.push,
                        size: 18,
                      ),
                      onPressed: () async {
                        await ref
                            .read(bodyProgressRepositoryProvider)
                            .deleteWeightLog(l.id!);
                        ref.read(bodyDataVersionProvider.notifier).state++;
                      },
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _statBox(String label, String val, {Color? accent}) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            val,
            style: TextStyle(
              color: accent ?? AppColors.primaryText,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
