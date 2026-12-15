import 'package:flutter/material.dart';

class AppMotion {
  AppMotion._();

  static const Duration buttonFeedback = Duration(milliseconds: 120);
  static const Duration smallTransition = Duration(milliseconds: 200);
  static const Duration screenTransition = Duration(milliseconds: 280);
  static const Duration cardEntrance = Duration(milliseconds: 350);
  static const Duration chartAnimation = Duration(milliseconds: 600);
  static const Duration celebration = Duration(milliseconds: 950);

  static const Curve easeOut = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;

  static Duration effective(BuildContext context, Duration duration) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return Duration.zero;
    }
    return duration;
  }
}
