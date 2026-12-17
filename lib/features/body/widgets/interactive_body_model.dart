import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../data/models/body_measurement_part.dart';
import '../../../data/repositories/body_progress_repository.dart';

class InteractiveBodyModel extends StatelessWidget {
  const InteractiveBodyModel({
    super.key,
    required this.unit,
    required this.latestByPart,
    required this.latestWeightKg,
    required this.weightUnit,
    required this.selectedPartKey,
    required this.onTapPart,
    required this.onTapScale,
  });

  final String unit; // 'cm' | 'in'
  final Map<String, BodyMeasurementRecord> latestByPart;
  final double? latestWeightKg;
  final String weightUnit; // 'kg' | 'lbs'
  final String? selectedPartKey;
  final ValueChanged<BodyPartDefinition> onTapPart;
  final VoidCallback onTapScale;

  static const double _imageAspectRatio = 524.0 / 1024.0;

  String _formatVal(BodyPartDefinition part) {
    final rec = latestByPart[part.key];
    if (rec == null) return '-- $unit';
    if (part.isPercentage) return '${rec.valueCm.toStringAsFixed(1)} %';
    final v = unit == 'in' ? rec.valueCm / 2.54 : rec.valueCm;
    return '${v.toStringAsFixed(1)} $unit';
  }

  String _formatScaleWeight() {
    final kg = latestWeightKg;
    if (kg == null) return '-- $weightUnit';
    final val = weightUnit == 'lbs' ? kg * 2.20462262 : kg;
    return '${val.toStringAsFixed(2)} $weightUnit';
  }

  @override
  Widget build(BuildContext context) {
    final calloutParts = BodyPartsCatalog.primaryCalloutKeys
        .map((k) => BodyPartsCatalog.byKey[k]!)
        .toList();

    final leftCallouts = <BodyPartDefinition>[];
    final rightCallouts = <BodyPartDefinition>[];
    for (final p in calloutParts) {
      if (p.frontCalloutLeft) {
        leftCallouts.add(p);
      } else {
        rightCallouts.add(p);
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        const totalH = 420.0;
        final labelW = (totalW * 0.275).clamp(84.0, 112.0);
        final maxBodyW = (totalW - (labelW * 2)).clamp(120.0, 260.0);

        // Preserve exact 524:1024 aspect ratio without distortion
        double bodyH = totalH;
        double bodyW = bodyH * _imageAspectRatio;
        if (bodyW > maxBodyW) {
          bodyW = maxBodyW;
          bodyH = bodyW / _imageAspectRatio;
        }
        final bodyLeft = (totalW - bodyW) / 2.0;
        final bodyTop = (totalH - bodyH) / 2.0;

        return SizedBox(
          width: totalW,
          height: totalH,
          child: Stack(
            children: [
              // Connecting lines from hotspots to left/right callout cards
              Positioned.fill(
                child: CustomPaint(
                  painter: _CalloutLinesPainter(
                    leftCallouts: leftCallouts,
                    rightCallouts: rightCallouts,
                    bodyLeft: bodyLeft,
                    bodyTop: bodyTop,
                    bodyWidth: bodyW,
                    bodyHeight: bodyH,
                    labelWidth: labelW,
                    totalHeight: totalH,
                    selectedPartKey: selectedPartKey,
                  ),
                ),
              ),

              // Supplied full-body male image standing on digital scale
              Positioned(
                left: bodyLeft,
                top: bodyTop,
                width: bodyW,
                height: bodyH,
                child: Image.asset(
                  'assets/body/body_front_scale.png',
                  fit: BoxFit.contain,
                ),
              ),

              // Interactive Digital Weighing Scale readout overlaid on the scale
              Positioned(
                left: bodyLeft + (bodyW * 0.08),
                right: bodyLeft + (bodyW * 0.08),
                top: bodyTop + (bodyH * 0.905),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTapScale,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.primaryOrange.withValues(alpha: 0.8),
                        width: 1.1,
                      ),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _formatScaleWeight(),
                        style: const TextStyle(
                          color: AppColors.primaryOrange,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Interactive Hotspot Dots (orange circle with subtle white center)
              ...calloutParts.where((p) => p.frontSpot != null).map((p) {
                final spot = p.frontSpot!;
                final cx = bodyLeft + (spot.dx * bodyW);
                final cy = bodyTop + (spot.dy * bodyH);
                final isSelected = selectedPartKey == p.key;

                return Positioned(
                  left: cx - 14,
                  top: cy - 14,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTapPart(p),
                    child: SizedBox(
                      width: 28,
                      height: 28,
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          width: isSelected ? 12 : 9.5,
                          height: isSelected ? 12 : 9.5,
                          decoration: BoxDecoration(
                            color: AppColors.primaryOrange,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.9),
                              width: isSelected ? 2.2 : 1.5,
                            ),
                          ),
                          child: Center(
                            child: Container(
                              width: 3,
                              height: 3,
                              decoration: const BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),

              // Left Callout Cards
              ...List.generate(leftCallouts.length, (i) {
                final p = leftCallouts[i];
                final y = _calloutY(i, leftCallouts.length, totalH);
                final isSelected = selectedPartKey == p.key;
                return Positioned(
                  left: 0,
                  top: y - 21,
                  width: labelW - 4,
                  child: _CalloutChip(
                    label: p.shortLabel,
                    value: _formatVal(p),
                    isSelected: isSelected,
                    onTap: () => onTapPart(p),
                  ),
                );
              }),

              // Right Callout Cards
              ...List.generate(rightCallouts.length, (i) {
                final p = rightCallouts[i];
                final y = _calloutY(i, rightCallouts.length, totalH);
                final isSelected = selectedPartKey == p.key;
                return Positioned(
                  right: 0,
                  top: y - 21,
                  width: labelW - 4,
                  child: _CalloutChip(
                    label: p.shortLabel,
                    value: _formatVal(p),
                    isSelected: isSelected,
                    onTap: () => onTapPart(p),
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  static double _calloutY(int index, int total, double totalH) {
    const topPad = 36.0;
    final usable = totalH - 86.0;
    if (total <= 1) return topPad + usable / 2;
    return topPad + (usable * (index / (total - 1)));
  }
}

class _CalloutChip extends StatelessWidget {
  const _CalloutChip({
    required this.label,
    required this.value,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primaryOrange.withValues(alpha: 0.16)
              : AppColors.cardBackground,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isSelected ? AppColors.primaryOrange : AppColors.border,
            width: isSelected ? 1.2 : 0.75,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: isSelected
                    ? AppColors.primaryOrange
                    : AppColors.secondaryText,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CalloutLinesPainter extends CustomPainter {
  const _CalloutLinesPainter({
    required this.leftCallouts,
    required this.rightCallouts,
    required this.bodyLeft,
    required this.bodyTop,
    required this.bodyWidth,
    required this.bodyHeight,
    required this.labelWidth,
    required this.totalHeight,
    required this.selectedPartKey,
  });

  final List<BodyPartDefinition> leftCallouts;
  final List<BodyPartDefinition> rightCallouts;
  final double bodyLeft;
  final double bodyTop;
  final double bodyWidth;
  final double bodyHeight;
  final double labelWidth;
  final double totalHeight;
  final String? selectedPartKey;

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < leftCallouts.length; i++) {
      final p = leftCallouts[i];
      final spot = p.frontSpot;
      if (spot == null) continue;
      final sx = bodyLeft + spot.dx * bodyWidth;
      final sy = bodyTop + spot.dy * bodyHeight;
      final cy = InteractiveBodyModel._calloutY(
        i,
        leftCallouts.length,
        totalHeight,
      );
      final lx = labelWidth - 4;
      final isSel = selectedPartKey == p.key;

      final paint = Paint()
        ..color = isSel
            ? AppColors.primaryOrange
            : AppColors.primaryOrange.withValues(alpha: 0.55)
        ..strokeWidth = isSel ? 1.5 : 0.9
        ..style = PaintingStyle.stroke;

      final path = Path()
        ..moveTo(lx, cy)
        ..lineTo(lx + 10, cy)
        ..lineTo(sx, sy);
      canvas.drawPath(path, paint);
    }

    for (int i = 0; i < rightCallouts.length; i++) {
      final p = rightCallouts[i];
      final spot = p.frontSpot;
      if (spot == null) continue;
      final sx = bodyLeft + spot.dx * bodyWidth;
      final sy = bodyTop + spot.dy * bodyHeight;
      final cy = InteractiveBodyModel._calloutY(
        i,
        rightCallouts.length,
        totalHeight,
      );
      final rx = size.width - labelWidth + 4;
      final isSel = selectedPartKey == p.key;

      final paint = Paint()
        ..color = isSel
            ? AppColors.primaryOrange
            : AppColors.primaryOrange.withValues(alpha: 0.55)
        ..strokeWidth = isSel ? 1.5 : 0.9
        ..style = PaintingStyle.stroke;

      final path = Path()
        ..moveTo(rx, cy)
        ..lineTo(rx - 10, cy)
        ..lineTo(sx, sy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _CalloutLinesPainter oldDelegate) =>
      oldDelegate.selectedPartKey != selectedPartKey;
}

String formatDisplayMeasurement(
  double valueCm,
  String unit, {
  bool isPct = false,
}) {
  if (isPct) return '${valueCm.toStringAsFixed(1)} %';
  final v = unit == 'in' ? valueCm / 2.54 : valueCm;
  return '${v.toStringAsFixed(1)} $unit';
}

String formatShortDateYmd(String ymd) {
  final dt = DateTime.tryParse(ymd);
  if (dt == null) return ymd;
  return DateFormat('MMM d, yyyy').format(dt);
}
