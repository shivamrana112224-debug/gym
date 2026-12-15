import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../data/models/physique_models.dart';

/// Displays progression charts for body weight and optional body measurements.
class PhysiqueMeasurementsScreen extends StatefulWidget {
  const PhysiqueMeasurementsScreen({super.key, required this.entries});

  final List<PhysiqueEntry> entries;

  @override
  State<PhysiqueMeasurementsScreen> createState() =>
      _PhysiqueMeasurementsScreenState();
}

enum _Metric {
  bodyWeight('Body Weight (kg)'),
  chest('Chest'),
  waist('Waist'),
  leftBiceps('Left Biceps'),
  rightBiceps('Right Biceps'),
  shoulders('Shoulders'),
  thighs('Thighs'),
  calves('Calves'),
  hips('Hips');

  const _Metric(this.label);
  final String label;
}

class _PhysiqueMeasurementsScreenState
    extends State<PhysiqueMeasurementsScreen> {
  _Metric _selectedMetric = _Metric.bodyWeight;

  double? _valueFor(PhysiqueEntry e, _Metric m) {
    switch (m) {
      case _Metric.bodyWeight:
        return e.bodyWeight;
      case _Metric.chest:
        return e.chest;
      case _Metric.waist:
        return e.waist;
      case _Metric.leftBiceps:
        return e.leftBiceps;
      case _Metric.rightBiceps:
        return e.rightBiceps;
      case _Metric.shoulders:
        return e.shoulders;
      case _Metric.thighs:
        return e.thighs;
      case _Metric.calves:
        return e.calves;
      case _Metric.hips:
        return e.hips;
    }
  }

  @override
  Widget build(BuildContext context) {
    final chronological = widget.entries.reversed.toList();
    final points = <({String date, double value, String unit})>[];
    for (final e in chronological) {
      final v = _valueFor(e, _selectedMetric);
      if (v != null) {
        points.add((
          date: e.entryDate,
          value: v,
          unit: _selectedMetric == _Metric.bodyWeight
              ? 'kg'
              : e.measurementUnit.label,
        ));
      }
    }

    final latest = points.isNotEmpty ? points.last : null;
    final first = points.isNotEmpty ? points.first : null;
    final delta = (latest != null && first != null && points.length > 1)
        ? latest.value - first.value
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Body Measurements')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _Metric.values.map((m) {
                return ChoiceChip(
                  label: Text(m.label),
                  selected: _selectedMetric == m,
                  selectedColor: AppColors.primaryOrange,
                  onSelected: (_) => setState(() => _selectedMetric = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _selectedMetric.label,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (latest != null)
                        Text(
                          '${latest.value.toStringAsFixed(1)} ${latest.unit}',
                          style: const TextStyle(
                            color: AppColors.primaryOrange,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                  if (delta != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Overall change: ${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(1)} ${latest!.unit}',
                      style: const TextStyle(
                        color: AppColors.secondaryText,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  if (points.isEmpty)
                    const SizedBox(
                      height: 160,
                      child: Center(
                        child: Text(
                          'No measurements recorded for this metric yet.',
                          style: TextStyle(color: AppColors.secondaryText),
                        ),
                      ),
                    )
                  else
                    SizedBox(
                      height: 200,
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
                                reservedSize: 42,
                                getTitlesWidget: (val, _) => Text(
                                  val.toStringAsFixed(0),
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
                                getTitlesWidget: (val, _) {
                                  final idx = val.toInt();
                                  if (idx < 0 || idx >= points.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      points[idx].date.substring(5),
                                      style: const TextStyle(
                                        color: AppColors.secondaryText,
                                        fontSize: 10,
                                      ),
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
                                  FlSpot(i.toDouble(), points[i].value),
                              ],
                              isCurved: points.length > 2,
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
            const SizedBox(height: 16),
            ...points.reversed.map(
              (p) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      p.date,
                      style: const TextStyle(
                        color: AppColors.primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${p.value.toStringAsFixed(1)} ${p.unit}',
                      style: const TextStyle(
                        color: AppColors.primaryOrange,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
