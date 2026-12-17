import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_motion.dart';
import '../../../data/models/body_measurement_part.dart';
import '../../../data/repositories/body_progress_repository.dart';

class InteractiveBodyModel extends StatefulWidget {
  const InteractiveBodyModel({
    super.key,
    required this.isFrontView,
    required this.unit,
    required this.latestByPart,
    required this.latestWeightKg,
    required this.weightUnit,
    required this.selectedPartKey,
    required this.onTapPart,
    required this.onTapScale,
  });

  final bool isFrontView;
  final String unit; // 'cm' | 'in'
  final Map<String, BodyMeasurementRecord> latestByPart;
  final double? latestWeightKg;
  final String weightUnit; // 'kg' | 'lbs'
  final String? selectedPartKey;
  final ValueChanged<BodyPartDefinition> onTapPart;
  final VoidCallback onTapScale;

  @override
  State<InteractiveBodyModel> createState() => _InteractiveBodyModelState();
}

class _InteractiveBodyModelState extends State<InteractiveBodyModel> {
  bool _zoomEnabled = false;

  String _formatVal(BodyPartDefinition part) {
    final rec = widget.latestByPart[part.key];
    if (rec == null) return '—';
    if (part.isPercentage) return '${rec.valueCm.toStringAsFixed(1)} %';
    final v = widget.unit == 'in' ? rec.valueCm / 2.54 : rec.valueCm;
    return '${v.toStringAsFixed(1)} ${widget.unit}';
  }

  String _formatScaleWeight() {
    final kg = widget.latestWeightKg;
    if (kg == null) return '— ${widget.weightUnit}';
    final val = widget.weightUnit == 'lbs' ? kg * 2.20462262 : kg;
    return '${val.toStringAsFixed(2)} ${widget.weightUnit}';
  }

  @override
  Widget build(BuildContext context) {
    final calloutParts = BodyPartsCatalog.primaryCalloutKeys
        .map((k) => BodyPartsCatalog.byKey[k]!)
        .toList();

    final leftCallouts = <BodyPartDefinition>[];
    final rightCallouts = <BodyPartDefinition>[];
    for (final p in calloutParts) {
      final isLeftSide = widget.isFrontView
          ? p.frontCalloutLeft
          : p.backCalloutLeft;
      if (isLeftSide) {
        leftCallouts.add(p);
      } else {
        rightCallouts.add(p);
      }
    }

    final modelContent = LayoutBuilder(
      builder: (context, constraints) {
        final totalW = constraints.maxWidth;
        const totalH = 420.0;
        const bodyH = 355.0;
        final labelW = (totalW * 0.28).clamp(84.0, 114.0);
        final bodyLeft = labelW;
        final bodyW = totalW - (labelW * 2);

        return SizedBox(
          width: totalW,
          height: totalH,
          child: Stack(
            children: [
              // Connecting lines from hotspots to left/right callout cards
              Positioned.fill(
                child: CustomPaint(
                  painter: _CalloutLinesPainter(
                    isFrontView: widget.isFrontView,
                    leftCallouts: leftCallouts,
                    rightCallouts: rightCallouts,
                    bodyLeft: bodyLeft,
                    bodyWidth: bodyW,
                    bodyHeight: bodyH,
                    labelWidth: labelW,
                    selectedPartKey: widget.selectedPartKey,
                  ),
                ),
              ),

              // Athletic Anatomical Male Figure
              Positioned(
                left: bodyLeft,
                top: 0,
                width: bodyW,
                height: bodyH,
                child: AnimatedSwitcher(
                  duration: AppMotion.effective(
                    context,
                    AppMotion.smallTransition,
                  ),
                  child: CustomPaint(
                    key: ValueKey(widget.isFrontView),
                    size: Size(bodyW, bodyH),
                    painter: _AnatomyBodyPainter(
                      isFrontView: widget.isFrontView,
                      selectedPartKey: widget.selectedPartKey,
                    ),
                  ),
                ),
              ),

              // Digital Weighing Scale underneath feet
              Positioned(
                left: bodyLeft + (bodyW * 0.06),
                right: bodyLeft + (bodyW * 0.06),
                bottom: 2,
                height: 70,
                child: _DigitalScaleWidget(
                  weightText: _formatScaleWeight(),
                  onTap: widget.onTapScale,
                ),
              ),

              // Interactive Hotspot Dots on the body
              ...BodyPartsCatalog.all
                  .where(
                    (p) =>
                        (widget.isFrontView ? p.frontSpot : p.backSpot) != null,
                  )
                  .map((p) {
                    final spot = widget.isFrontView
                        ? p.frontSpot!
                        : p.backSpot!;
                    final cx = bodyLeft + (spot.dx * bodyW);
                    final cy = spot.dy * bodyH;
                    final isSelected = widget.selectedPartKey == p.key;
                    final hasData = widget.latestByPart.containsKey(p.key);

                    return Positioned(
                      left: cx - 12,
                      top: cy - 12,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onTapPart(p),
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: Center(
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              width: isSelected ? 12 : (hasData ? 9 : 7),
                              height: isSelected ? 12 : (hasData ? 9 : 7),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? Colors.white
                                    : (hasData
                                          ? AppColors.primaryOrange
                                          : AppColors.secondaryOrange
                                                .withValues(alpha: 0.7)),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.primaryOrange,
                                  width: isSelected ? 2.2 : 1.2,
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
                final y = _calloutY(i, leftCallouts.length, bodyH);
                final isSelected = widget.selectedPartKey == p.key;
                return Positioned(
                  left: 0,
                  top: y - 20,
                  width: labelW - 6,
                  child: _CalloutChip(
                    label: p.shortLabel,
                    value: _formatVal(p),
                    isSelected: isSelected,
                    onTap: () => widget.onTapPart(p),
                  ),
                );
              }),

              // Right Callout Cards
              ...List.generate(rightCallouts.length, (i) {
                final p = rightCallouts[i];
                final y = _calloutY(i, rightCallouts.length, bodyH);
                final isSelected = widget.selectedPartKey == p.key;
                return Positioned(
                  right: 0,
                  top: y - 20,
                  width: labelW - 6,
                  child: _CalloutChip(
                    label: p.shortLabel,
                    value: _formatVal(p),
                    isSelected: isSelected,
                    onTap: () => widget.onTapPart(p),
                  ),
                );
              }),

              // Orientation L / R indicators
              Positioned(
                left: bodyLeft + 2,
                top: 4,
                child: _orientationBadge(widget.isFrontView ? 'R' : 'L'),
              ),
              Positioned(
                right: bodyLeft + 2,
                top: 4,
                child: _orientationBadge(widget.isFrontView ? 'L' : 'R'),
              ),

              // Zoom toggle button
              Positioned(
                right: bodyLeft + 2,
                bottom: 76,
                child: InkWell(
                  onTap: () => setState(() => _zoomEnabled = !_zoomEnabled),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _zoomEnabled
                          ? AppColors.primaryOrange
                          : AppColors.cardBackground.withValues(alpha: 0.9),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _zoomEnabled
                            ? AppColors.primaryOrange
                            : AppColors.border,
                        width: 0.8,
                      ),
                    ),
                    child: Icon(
                      _zoomEnabled
                          ? Icons.zoom_out_rounded
                          : Icons.zoom_in_rounded,
                      size: 16,
                      color: _zoomEnabled
                          ? Colors.white
                          : AppColors.secondaryText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (_zoomEnabled) {
      return InteractiveViewer(
        minScale: 1.0,
        maxScale: 2.4,
        child: modelContent,
      );
    }
    return modelContent;
  }

  static double _calloutY(int index, int total, double bodyH) {
    const topPad = 32.0;
    final usable = bodyH - 54.0;
    if (total <= 1) return topPad + usable / 2;
    return topPad + (usable * (index / (total - 1)));
  }

  Widget _orientationBadge(String side) {
    return Container(
      width: 20,
      height: 20,
      decoration: BoxDecoration(
        color: AppColors.elevatedSurface.withValues(alpha: 0.85),
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.border, width: 0.7),
      ),
      child: Center(
        child: Text(
          side,
          style: const TextStyle(
            color: AppColors.secondaryText,
            fontSize: 10,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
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

class _DigitalScaleWidget extends StatelessWidget {
  const _DigitalScaleWidget({required this.weightText, required this.onTap});

  final String weightText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF252830), Color(0xFF14161A)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.primaryOrange.withValues(alpha: 0.65),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border, width: 0.8),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  weightText,
                  style: const TextStyle(
                    color: AppColors.primaryOrange,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            const Text(
              'Tap scale to log weight',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.mutedText,
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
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
    required this.isFrontView,
    required this.leftCallouts,
    required this.rightCallouts,
    required this.bodyLeft,
    required this.bodyWidth,
    required this.bodyHeight,
    required this.labelWidth,
    required this.selectedPartKey,
  });

  final bool isFrontView;
  final List<BodyPartDefinition> leftCallouts;
  final List<BodyPartDefinition> rightCallouts;
  final double bodyLeft;
  final double bodyWidth;
  final double bodyHeight;
  final double labelWidth;
  final String? selectedPartKey;

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < leftCallouts.length; i++) {
      final p = leftCallouts[i];
      final spot = isFrontView ? p.frontSpot : p.backSpot;
      if (spot == null) continue;
      final sx = bodyLeft + spot.dx * bodyWidth;
      final sy = spot.dy * bodyHeight;
      final cy = _InteractiveBodyModelState._calloutY(
        i,
        leftCallouts.length,
        bodyHeight,
      );
      final lx = labelWidth - 6;
      final isSel = selectedPartKey == p.key;

      final paint = Paint()
        ..color = isSel
            ? AppColors.primaryOrange
            : AppColors.primaryOrange.withValues(alpha: 0.45)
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
      final spot = isFrontView ? p.frontSpot : p.backSpot;
      if (spot == null) continue;
      final sx = bodyLeft + spot.dx * bodyWidth;
      final sy = spot.dy * bodyHeight;
      final cy = _InteractiveBodyModelState._calloutY(
        i,
        rightCallouts.length,
        bodyHeight,
      );
      final rx = size.width - labelWidth + 6;
      final isSel = selectedPartKey == p.key;

      final paint = Paint()
        ..color = isSel
            ? AppColors.primaryOrange
            : AppColors.primaryOrange.withValues(alpha: 0.45)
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
      oldDelegate.isFrontView != isFrontView ||
      oldDelegate.selectedPartKey != selectedPartKey;
}

class _AnatomyBodyPainter extends CustomPainter {
  const _AnatomyBodyPainter({
    required this.isFrontView,
    required this.selectedPartKey,
  });

  final bool isFrontView;
  final String? selectedPartKey;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final baseFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF4B372B), Color(0xFF2D2420), Color(0xFF1F1D1E)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));

    final rimStroke = Paint()
      ..color = AppColors.secondaryOrange.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    final muscleLine = Paint()
      ..color = AppColors.primaryOrange.withValues(alpha: 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    final shortsPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF23262E), Color(0xFF14161A)],
      ).createShader(Rect.fromLTWH(0, h * 0.45, w, h * 0.16));

    // Head
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.085),
        width: w * 0.17,
        height: h * 0.105,
      ),
      baseFill,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.085),
        width: w * 0.17,
        height: h * 0.105,
      ),
      rimStroke,
    );

    // Neck & Traps
    final neckPath = Path()
      ..moveTo(w * 0.44, h * 0.13)
      ..lineTo(w * 0.56, h * 0.13)
      ..lineTo(w * 0.64, h * 0.19)
      ..lineTo(w * 0.36, h * 0.19)
      ..close();
    canvas.drawPath(neckPath, baseFill);
    canvas.drawPath(neckPath, rimStroke);

    // Torso (Shoulders -> Chest -> Waist -> Hips)
    final torso = Path()
      ..moveTo(w * 0.31, h * 0.195)
      ..quadraticBezierTo(w * 0.50, h * 0.175, w * 0.69, h * 0.195)
      ..lineTo(w * 0.65, h * 0.32)
      ..quadraticBezierTo(w * 0.61, h * 0.41, w * 0.61, h * 0.47)
      ..lineTo(w * 0.63, h * 0.53)
      ..lineTo(w * 0.37, h * 0.53)
      ..lineTo(w * 0.39, h * 0.47)
      ..quadraticBezierTo(w * 0.39, h * 0.41, w * 0.35, h * 0.32)
      ..close();
    canvas.drawPath(torso, baseFill);
    canvas.drawPath(torso, rimStroke);

    // Arms (viewer's left & right)
    void drawArm({required bool viewerLeft}) {
      final sign = viewerLeft ? -1.0 : 1.0;
      final cx = w * 0.50;
      final arm = Path()
        ..moveTo(cx + sign * w * 0.18, h * 0.20)
        ..quadraticBezierTo(
          cx + sign * w * 0.27,
          h * 0.26,
          cx + sign * w * 0.25,
          h * 0.34,
        )
        ..quadraticBezierTo(
          cx + sign * w * 0.29,
          h * 0.40,
          cx + sign * w * 0.31,
          h * 0.48,
        )
        ..lineTo(cx + sign * w * 0.33, h * 0.535)
        ..lineTo(cx + sign * w * 0.27, h * 0.535)
        ..lineTo(cx + sign * w * 0.23, h * 0.47)
        ..quadraticBezierTo(
          cx + sign * w * 0.20,
          h * 0.39,
          cx + sign * w * 0.18,
          h * 0.33,
        )
        ..close();
      canvas.drawPath(arm, baseFill);
      canvas.drawPath(arm, rimStroke);
    }

    drawArm(viewerLeft: true);
    drawArm(viewerLeft: false);

    // Legs (viewer's left & right)
    void drawLeg({required bool viewerLeft}) {
      final sign = viewerLeft ? -1.0 : 1.0;
      final cx = w * 0.50;
      final leg = Path()
        ..moveTo(cx + sign * w * 0.02, h * 0.52)
        ..lineTo(cx + sign * w * 0.135, h * 0.52)
        ..quadraticBezierTo(
          cx + sign * w * 0.15,
          h * 0.62,
          cx + sign * w * 0.125,
          h * 0.71,
        )
        ..quadraticBezierTo(
          cx + sign * w * 0.145,
          h * 0.80,
          cx + sign * w * 0.115,
          h * 0.90,
        )
        ..lineTo(cx + sign * w * 0.13, h * 0.945)
        ..lineTo(cx + sign * w * 0.045, h * 0.945)
        ..lineTo(cx + sign * w * 0.055, h * 0.895)
        ..quadraticBezierTo(
          cx + sign * w * 0.04,
          h * 0.79,
          cx + sign * w * 0.055,
          h * 0.71,
        )
        ..quadraticBezierTo(
          cx + sign * w * 0.03,
          h * 0.62,
          cx + sign * w * 0.02,
          h * 0.52,
        )
        ..close();
      canvas.drawPath(leg, baseFill);
      canvas.drawPath(leg, rimStroke);
    }

    drawLeg(viewerLeft: true);
    drawLeg(viewerLeft: false);

    // Athletic Shorts
    final shorts = Path()
      ..moveTo(w * 0.37, h * 0.46)
      ..lineTo(w * 0.63, h * 0.46)
      ..lineTo(w * 0.65, h * 0.585)
      ..lineTo(w * 0.515, h * 0.585)
      ..lineTo(w * 0.50, h * 0.53)
      ..lineTo(w * 0.485, h * 0.585)
      ..lineTo(w * 0.35, h * 0.585)
      ..close();
    canvas.drawPath(shorts, shortsPaint);
    canvas.drawPath(shorts, rimStroke);

    // Anatomical muscle definition lines (Front vs Back)
    if (isFrontView) {
      // Pectoral & sternum lines
      canvas.drawLine(
        Offset(w * 0.50, h * 0.21),
        Offset(w * 0.50, h * 0.45),
        muscleLine,
      );
      canvas.drawArc(
        Rect.fromLTWH(w * 0.37, h * 0.23, w * 0.125, h * 0.065),
        0.1,
        2.8,
        false,
        muscleLine,
      );
      canvas.drawArc(
        Rect.fromLTWH(w * 0.505, h * 0.23, w * 0.125, h * 0.065),
        0.2,
        2.8,
        false,
        muscleLine,
      );
      // Six-pack segments
      for (final y in [0.33, 0.375, 0.42]) {
        canvas.drawLine(
          Offset(w * 0.44, h * y),
          Offset(w * 0.56, h * y),
          muscleLine,
        );
      }
    } else {
      // Spine & Lat V-taper lines
      canvas.drawLine(
        Offset(w * 0.50, h * 0.18),
        Offset(w * 0.50, h * 0.45),
        muscleLine,
      );
      canvas.drawLine(
        Offset(w * 0.37, h * 0.23),
        Offset(w * 0.49, h * 0.35),
        muscleLine,
      );
      canvas.drawLine(
        Offset(w * 0.63, h * 0.23),
        Offset(w * 0.51, h * 0.35),
        muscleLine,
      );
    }

    // Highlight selected part with warm orange glow
    if (selectedPartKey != null) {
      final part = BodyPartsCatalog.byKey[selectedPartKey!];
      final spot = isFrontView ? part?.frontSpot : part?.backSpot;
      if (spot != null) {
        final highlightPaint = Paint()
          ..color = AppColors.primaryOrange.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
        canvas.drawCircle(Offset(spot.dx * w, spot.dy * h), 18, highlightPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _AnatomyBodyPainter oldDelegate) =>
      oldDelegate.isFrontView != isFrontView ||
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
