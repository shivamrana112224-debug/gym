import 'package:flutter/material.dart';

import '../../data/models/enums.dart';
import '../theme/app_colors.dart';

class SessionStatusChip extends StatelessWidget {
  const SessionStatusChip({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  factory SessionStatusChip.fromSession({
    required SessionStatus status,
    required int completedSets,
    required int completedDropSets,
  }) {
    if (status == SessionStatus.completed) {
      return const SessionStatusChip(
        label: 'Completed',
        color: AppColors.success,
        icon: Icons.check_rounded,
      );
    }
    if (status == SessionStatus.partial) {
      return const SessionStatusChip(
        label: 'Partial',
        color: AppColors.warningAmber,
      );
    }
    if (completedSets == 0 && completedDropSets == 0) {
      return const SessionStatusChip(
        label: 'Not Started',
        color: AppColors.restGrey,
      );
    }
    return const SessionStatusChip(
      label: 'In Progress',
      color: AppColors.primaryOrange,
    );
  }

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
