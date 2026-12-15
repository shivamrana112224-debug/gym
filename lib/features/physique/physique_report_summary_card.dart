import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';

/// Compact summary of Physique Progress entries for Weekly & Monthly Reports.
/// Never displays private photos or videos directly in workout reports.
class PhysiqueReportSummaryCard extends ConsumerWidget {
  const PhysiqueReportSummaryCard({super.key, required this.daysWindow});

  final int daysWindow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(physiqueEntriesProvider).valueOrNull ?? const [];
    final cutoff = DateTime.now().subtract(Duration(days: daysWindow));

    final inWindow = entries.where((e) {
      final d = DateTime.tryParse(e.entryDate);
      return d != null && !d.isBefore(cutoff);
    }).toList();

    if (inWindow.isEmpty) return const SizedBox.shrink();

    final weights = inWindow
        .where((e) => e.bodyWeight != null)
        .map((e) => e.bodyWeight!)
        .toList();
    final photoCount = inWindow.fold<int>(0, (s, e) => s + e.photoCount);
    final videoCount = inWindow.fold<int>(0, (s, e) => s + e.videoCount);

    String weightText = 'Not recorded';
    if (weights.length >= 2) {
      final latest = weights.first;
      final earliest = weights.last;
      final diff = latest - earliest;
      weightText =
          '${latest.toStringAsFixed(1)} kg (${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)} kg)';
    } else if (weights.length == 1) {
      weightText = '${weights.first.toStringAsFixed(1)} kg';
    }

    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.accessibility_new,
                color: AppColors.primaryOrange,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'Physique Journal Summary',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _row('Body Weight', weightText),
          const SizedBox(height: 6),
          _row('Journal Entries', '${inWindow.length}'),
          const SizedBox(height: 6),
          _row(
            'Photos / Videos Logged',
            '$photoCount photos · $videoCount videos',
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 13),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
