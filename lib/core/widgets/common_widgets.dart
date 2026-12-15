import 'package:flutter/material.dart';

import '../../data/models/enums.dart';
import '../theme/app_colors.dart';
import '../theme/app_motion.dart';

class CategoryBadge extends StatelessWidget {
  const CategoryBadge({
    super.key,
    required this.label,
    required this.color,
    this.compact = false,
  });

  factory CategoryBadge.forCategory(
    WorkoutCategory category, {
    bool compact = false,
  }) {
    return CategoryBadge(
      label: category.label,
      color: AppColors.forCategory(category),
      compact: compact,
    );
  }

  factory CategoryBadge.dropSet({bool compact = true}) {
    return CategoryBadge(
      label: compact ? 'Drop (Opt)' : 'Drop Set (Optional)',
      color: AppColors.dropSet,
      compact: compact,
    );
  }

  final String label;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class MuscleGroupChip extends StatelessWidget {
  const MuscleGroupChip({
    super.key,
    required this.label,
    this.isPrimary = false,
  });

  final String label;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isPrimary
            ? AppColors.primaryOrange.withValues(alpha: 0.16)
            : AppColors.cardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isPrimary
              ? AppColors.primaryOrange.withValues(alpha: 0.45)
              : AppColors.border,
          width: 0.8,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: isPrimary ? AppColors.primaryOrange : AppColors.secondaryText,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class WorkoutProgressBar extends StatelessWidget {
  const WorkoutProgressBar({
    super.key,
    required this.ratio,
    required this.label,
    this.isCompleted = false,
  });

  final double ratio;
  final String label;
  final bool isCompleted;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
      duration: AppMotion.effective(context, AppMotion.smallTransition),
      curve: AppMotion.easeOut,
      builder: (context, animRatio, _) {
        final percent = (animRatio * 100).round();
        return Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: isCompleted
                        ? AppColors.success
                        : AppColors.secondaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '$percent%',
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: animRatio,
                minHeight: 6,
                backgroundColor: AppColors.cardBackground,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isCompleted ? AppColors.success : AppColors.limeAccent,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class PrimaryBlueButton extends StatefulWidget {
  const PrimaryBlueButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.trailingIcon,
    this.isSecondary = false,
    this.height = 52,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final IconData? trailingIcon;
  final bool isSecondary;
  final double height;

  @override
  State<PrimaryBlueButton> createState() => _PrimaryBlueButtonState();
}

class _PrimaryBlueButtonState extends State<PrimaryBlueButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;
    final bgColor = widget.isSecondary
        ? AppColors.cardBackground
        : (disabled ? AppColors.border : AppColors.primaryOrange);
    final fgColor = disabled ? AppColors.secondaryText : AppColors.primaryText;

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled ? null : (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: AppMotion.effective(context, AppMotion.buttonFeedback),
        curve: AppMotion.easeOut,
        child: SizedBox(
          width: double.infinity,
          height: widget.height,
          child: Material(
            color: bgColor,
            borderRadius: BorderRadius.circular(13),
            child: InkWell(
              onTap: widget.onPressed,
              borderRadius: BorderRadius.circular(13),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: widget.isSecondary
                      ? Border.all(color: AppColors.border)
                      : null,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.icon != null) ...[
                      Icon(widget.icon, color: fgColor, size: 18),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      widget.label,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (widget.trailingIcon != null) ...[
                      const SizedBox(width: 6),
                      Icon(widget.trailingIcon, color: fgColor, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class StaggeredFadeSlide extends StatelessWidget {
  const StaggeredFadeSlide({
    super.key,
    required this.index,
    required this.child,
    this.animate = true,
  });

  final int index;
  final Widget child;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (!animate || reduceMotion) return child;

    final delayMs = (index * 40).clamp(0, 200);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: 260 + delayMs),
      curve: AppMotion.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1 - value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}
