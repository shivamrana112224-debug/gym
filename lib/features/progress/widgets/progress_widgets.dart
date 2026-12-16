import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../data/repositories/analytics_repository.dart';

class AnimatedSparkline extends StatelessWidget {
  const AnimatedSparkline({
    super.key,
    required this.values,
    this.color = AppColors.primaryOrange,
  });

  final List<double> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final hasData = values.length >= 2 && values.any((v) => v > 0);
    if (!hasData) return const SizedBox(width: 48, height: 26);

    return SizedBox(
      width: 56,
      height: 28,
      child: LineChart(
        duration: AppMotion.effective(context, AppMotion.chartAnimation),
        curve: AppMotion.easeOut,
        LineChartData(
          gridData: const FlGridData(show: false),
          titlesData: const FlTitlesData(show: false),
          borderData: FlBorderData(show: false),
          lineTouchData: const LineTouchData(enabled: false),
          lineBarsData: [
            LineChartBarData(
              spots: List.generate(
                values.length,
                (i) => FlSpot(i.toDouble(), values[i]),
              ),
              isCurved: true,
              color: color,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    color.withValues(alpha: 0.35),
                    color.withValues(alpha: 0.0),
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

class PremiumStatCard extends StatelessWidget {
  const PremiumStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.suffix,
    required this.deltaText,
    required this.isPositive,
    this.accentColor = AppColors.primaryOrange,
    this.sparklineValues = const [],
  });

  final IconData icon;
  final String label;
  final int value;
  final String suffix;
  final String deltaText;
  final bool isPositive;
  final Color accentColor;
  final List<double> sparklineValues;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accentColor.withValues(alpha: 0.16),
            const Color(0xFF141414),
          ],
        ),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.50),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TweenAnimationBuilder<int>(
                      tween: IntTween(begin: 0, end: value),
                      duration: AppMotion.effective(
                        context,
                        AppMotion.chartAnimation,
                      ),
                      curve: AppMotion.easeOut,
                      builder: (context, animVal, _) {
                        return Text(
                          '$animVal$suffix',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 2),
                    Text(
                      deltaText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isPositive
                            ? AppColors.success
                            : AppColors.secondaryText,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              AnimatedSparkline(values: sparklineValues, color: accentColor),
            ],
          ),
        ],
      ),
    );
  }
}

class TrainingVolumeChart extends StatelessWidget {
  const TrainingVolumeChart({super.key, required this.buckets});

  final List<WeeklyBucket> buckets;

  @override
  Widget build(BuildContext context) {
    final hasAny = buckets.any((b) => b.value > 0);
    final maxVal = buckets.fold<double>(0, (m, b) => b.value > m ? b.value : m);
    final maxY = maxVal <= 0 ? 100.0 : (maxVal * 1.2);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primaryOrange.withValues(alpha: 0.14),
            const Color(0xFF141414),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.48),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.primaryOrange.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  size: 16,
                  color: AppColors.primaryOrange,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Training Volume (kg)',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (!hasAny)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  'Log completed sets to see your weekly training volume trend.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 165,
              child: LineChart(
                duration: AppMotion.effective(
                  context,
                  AppMotion.chartAnimation,
                ),
                curve: AppMotion.easeOut,
                LineChartData(
                  minY: 0,
                  maxY: maxY,
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => AppColors.secondaryBackground,
                      getTooltipItems: (spots) => spots
                          .map(
                            (s) => LineTooltipItem(
                              '${s.y.round()} kg',
                              const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) =>
                        const FlLine(color: AppColors.border, strokeWidth: 0.7),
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
                        reservedSize: 40,
                        getTitlesWidget: (v, _) {
                          final label = v >= 1000
                              ? '${(v / 1000).toStringAsFixed(1)}K'
                              : v.toInt().toString();
                          return Text(
                            label,
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 10,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (v, _) {
                          final i = v.toInt();
                          if (i < 0 || i >= buckets.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              buckets[i].label,
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: List.generate(
                        buckets.length,
                        (i) => FlSpot(i.toDouble(), buckets[i].value),
                      ),
                      isCurved: true,
                      color: AppColors.primaryOrange,
                      barWidth: 3,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                          radius: 3.5,
                          color: AppColors.primaryOrange,
                          strokeWidth: 1.5,
                          strokeColor: AppColors.primaryText,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.primaryOrange.withValues(alpha: 0.30),
                            AppColors.primaryOrange.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MuscleVolumeDonut extends StatelessWidget {
  const MuscleVolumeDonut({super.key, required this.groupedMuscleSets});

  final Map<String, int> groupedMuscleSets;

  static const List<(String, Color)> _categories = [
    ('Chest', AppColors.push),
    ('Back/Lats', AppColors.pull),
    ('Legs', AppColors.legs),
    ('Shoulders', AppColors.shouldersBlue),
    ('Arms', AppColors.dropSet),
  ];

  @override
  Widget build(BuildContext context) {
    final totalSets = groupedMuscleSets.values.fold<int>(0, (s, v) => s + v);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.dropSet.withValues(alpha: 0.15),
            const Color(0xFF141414),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.dropSet.withValues(alpha: 0.48),
          width: 0.9,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: AppColors.dropSet.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.fitness_center_rounded,
                  size: 16,
                  color: AppColors.dropSet,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Muscle Group Volume',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (totalSets == 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Center(
                child: Text(
                  'Completed sets by muscle group will appear here.',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 118,
                  height: 118,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        duration: AppMotion.effective(
                          context,
                          AppMotion.chartAnimation,
                        ),
                        curve: AppMotion.easeOut,
                        PieChartData(
                          centerSpaceRadius: 34,
                          sectionsSpace: 2,
                          sections: _categories
                              .where((c) => (groupedMuscleSets[c.$1] ?? 0) > 0)
                              .map(
                                (c) => PieChartSectionData(
                                  value: (groupedMuscleSets[c.$1] ?? 0)
                                      .toDouble(),
                                  color: c.$2,
                                  radius: 18,
                                  showTitle: false,
                                ),
                              )
                              .toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            '$totalSets',
                            style: const TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Text(
                            'Sets',
                            style: TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    children: _categories.map((c) {
                      final count = groupedMuscleSets[c.$1] ?? 0;
                      final pct = totalSets > 0
                          ? (count / totalSets * 100).round()
                          : 0;
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.$2,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: Text(
                                c.$1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                            Text(
                              '$count sets',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 32,
                              child: Text(
                                '$pct%',
                                textAlign: TextAlign.right,
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
