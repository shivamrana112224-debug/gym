import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../data/repositories/body_progress_repository.dart';

class BodyMeasurementsView extends ConsumerStatefulWidget {
  const BodyMeasurementsView({super.key});

  @override
  ConsumerState<BodyMeasurementsView> createState() =>
      _BodyMeasurementsViewState();
}

class _BodyMeasurementsViewState extends ConsumerState<BodyMeasurementsView> {
  String _selectedField = 'chest';

  static const _fields = [
    ('chest', 'Chest'),
    ('shoulders', 'Shoulders'),
    ('waist', 'Waist'),
    ('hips', 'Hips'),
    ('left_biceps', 'L Biceps'),
    ('right_biceps', 'R Biceps'),
    ('left_forearm', 'L Forearm'),
    ('right_forearm', 'R Forearm'),
    ('left_thigh', 'L Thigh'),
    ('right_thigh', 'R Thigh'),
    ('left_calf', 'L Calf'),
    ('right_calf', 'R Calf'),
    ('neck', 'Neck'),
    ('body_fat_pct', 'Body Fat %'),
  ];

  double? _valueOf(BodyMeasurementLog m, String key) {
    switch (key) {
      case 'chest':
        return m.chest;
      case 'shoulders':
        return m.shoulders;
      case 'waist':
        return m.waist;
      case 'hips':
        return m.hips;
      case 'left_biceps':
        return m.leftBiceps;
      case 'right_biceps':
        return m.rightBiceps;
      case 'left_forearm':
        return m.leftForearm;
      case 'right_forearm':
        return m.rightForearm;
      case 'left_thigh':
        return m.leftThigh;
      case 'right_thigh':
        return m.rightThigh;
      case 'left_calf':
        return m.leftCalf;
      case 'right_calf':
        return m.rightCalf;
      case 'neck':
        return m.neck;
      case 'body_fat_pct':
        return m.bodyFatPct;
      default:
        return null;
    }
  }

  Future<void> _addOrEdit([BodyMeasurementLog? existing]) async {
    var date = existing != null
        ? (DateTime.tryParse(existing.logDate) ?? DateTime.now())
        : DateTime.now();
    var unit = existing?.unit ?? 'cm';

    final ctrls = <String, TextEditingController>{
      for (final f in _fields)
        f.$1: TextEditingController(
          text: existing != null && _valueOf(existing, f.$1) != null
              ? _valueOf(existing, f.$1)!.toStringAsFixed(1)
              : '',
        ),
    };
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');

    double? p(String k) {
      final t = ctrls[k]!.text.trim();
      return t.isEmpty ? null : double.tryParse(t.replaceAll(',', '.'));
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          backgroundColor: AppColors.cardBackground,
          title: Text(
            existing == null ? 'Log Measurements' : 'Edit Measurements',
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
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
                        child: const Text('Date'),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Text('Unit: '),
                      ChoiceChip(
                        label: const Text('cm'),
                        selected: unit == 'cm',
                        onSelected: (_) => setS(() => unit = 'cm'),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('in'),
                        selected: unit == 'in',
                        onSelected: (_) => setS(() => unit = 'in'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (var i = 0; i < _fields.length; i += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: ctrls[_fields[i].$1],
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: InputDecoration(
                                labelText: _fields[i].$2,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          if (i + 1 < _fields.length)
                            Expanded(
                              child: TextField(
                                controller: ctrls[_fields[i + 1].$1],
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                decoration: InputDecoration(
                                  labelText: _fields[i + 1].$2,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  TextField(
                    controller: notesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Notes (optional)',
                    ),
                  ),
                ],
              ),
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
    final now = DateTime.now().toIso8601String();
    await ref
        .read(bodyProgressRepositoryProvider)
        .saveMeasurementLog(
          BodyMeasurementLog(
            id: existing?.id,
            logDate: DateFormat('yyyy-MM-dd').format(date),
            unit: unit,
            chest: p('chest'),
            shoulders: p('shoulders'),
            waist: p('waist'),
            hips: p('hips'),
            leftBiceps: p('left_biceps'),
            rightBiceps: p('right_biceps'),
            leftForearm: p('left_forearm'),
            rightForearm: p('right_forearm'),
            leftThigh: p('left_thigh'),
            rightThigh: p('right_thigh'),
            leftCalf: p('left_calf'),
            rightCalf: p('right_calf'),
            neck: p('neck'),
            bodyFatPct: p('body_fat_pct'),
            notes: notesCtrl.text.trim(),
            createdAt: existing?.createdAt ?? now,
            updatedAt: now,
          ),
        );
    ref.read(bodyDataVersionProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final logsAsync = ref.watch(bodyMeasurementLogsProvider);

    return logsAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Error: $e')),
      data: (logs) {
        final chronological = logs.reversed.toList();
        final points = <({String date, double val, String unit})>[];
        for (final m in chronological) {
          final v = _valueOf(m, _selectedField);
          if (v != null) {
            points.add((
              date: m.logDate,
              val: v,
              unit: _selectedField == 'body_fat_pct' ? '%' : m.unit,
            ));
          }
        }

        return ListView(
          key: const PageStorageKey('body_measurements_scroll'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SizedBox(
              height: 46,
              child: ElevatedButton.icon(
                onPressed: () => _addOrEdit(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Log Body Measurements'),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _fields.map((f) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(f.$2, style: const TextStyle(fontSize: 12)),
                      selected: _selectedField == f.$1,
                      selectedColor: AppColors.primaryOrange,
                      onSelected: (_) => setState(() => _selectedField = f.$1),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),
            if (points.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: const Text(
                  'No measurements logged for this metric yet. All fields are optional.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.secondaryText),
                ),
              )
            else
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _fields.firstWhere((e) => e.$1 == _selectedField).$2,
                          style: const TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${points.last.val.toStringAsFixed(1)} ${points.last.unit}',
                          style: const TextStyle(
                            color: AppColors.primaryOrange,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 170,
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
                                reservedSize: 36,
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
                                interval: (points.length / 4)
                                    .ceilToDouble()
                                    .clamp(1, 99),
                                getTitlesWidget: (v, _) {
                                  final idx = v.toInt();
                                  if (idx < 0 || idx >= points.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Text(
                                    points[idx].date.substring(5),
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
                                for (var i = 0; i < points.length; i++)
                                  FlSpot(i.toDouble(), points[i].val),
                              ],
                              isCurved: points.length > 2,
                              color: AppColors.success,
                              barWidth: 3,
                              dotData: const FlDotData(show: true),
                              belowBarData: BarAreaData(
                                show: true,
                                color: AppColors.success.withValues(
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
            const SizedBox(height: 12),
            ...logs.map(
              (m) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: ListTile(
                  onTap: () => _addOrEdit(m),
                  title: Text(
                    m.logDate,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    [
                      if (m.chest != null) 'Chest ${m.chest}${m.unit}',
                      if (m.waist != null) 'Waist ${m.waist}${m.unit}',
                      if (m.leftBiceps != null) 'Arms ${m.leftBiceps}${m.unit}',
                      if (m.bodyFatPct != null) 'BF ${m.bodyFatPct}%',
                    ].join(' · '),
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
                          .deleteMeasurementLog(m.id!);
                      ref.read(bodyDataVersionProvider.notifier).state++;
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
