import 'package:flutter/material.dart';

import '../../data/models/enums.dart';

/// Centralized Premium Athletic Dark color palette.
/// Follows the 80% neutral dark surfaces, 15% orange branding, 5% semantic accents ratio.
class AppColors {
  AppColors._();

  // Neutral dark surfaces (80%)
  static const Color background = Color(0xFF101114);
  static const Color secondaryBackground = Color(0xFF15171B);
  static const Color cardBackground = Color(0xFF191B20);
  static const Color elevatedSurface = Color(0xFF22252B);
  static const Color inputBackground = Color(0xFF15171B);
  static const Color whiteSurface = Color(0xFFF5F7FA);

  // Typography
  static const Color primaryText = Color(0xFFF5F7FA);
  static const Color secondaryText = Color(0xFFA1A7B3);
  static const Color mutedText = Color(0xFF777E8B);

  // Subtle borders
  static const Color border = Color(0xFF30343C);

  // Brand orange (15%)
  static const Color primaryOrange = Color(0xFFFF8200);
  static const Color secondaryOrange = Color(0xFFFFAA45);

  // Semantic accents (5%)
  static const Color success = Color(0xFF22C55E);
  static const Color limeAccent = Color(0xFF22C55E);
  static const Color error = Color(0xFFFF525F);
  static const Color redAccent = Color(0xFFFF525F);
  static const Color info = Color(0xFF38BDF8);
  static const Color shouldersBlue = Color(0xFF38BDF8);
  static const Color dropSet = Color(0xFFA855F7);
  static const Color purpleAccent = Color(0xFFA855F7);
  static const Color yellowAccent = Color(0xFFFACC15);
  static const Color warningAmber = Color(0xFFFACC15);

  // Nutrition accents
  static const Color protein = Color(0xFF22C55E);
  static const Color carbs = Color(0xFFFACC15);
  static const Color fats = Color(0xFFA855F7);
  static const Color water = Color(0xFF38BDF8);

  // Category & Calendar accents
  static const Color push = Color(0xFFFF525F);
  static const Color pull = Color(0xFF22C55E);
  static const Color legs = Color(0xFFFACC15);
  static const Color partialAmber = Color(0xFFFF8200);
  static const Color restGrey = Color(0xFF94A3B8);

  // Legacy aliases preserved for compatibility
  static const Color primaryBlue = primaryOrange;
  static const Color secondaryBlue = primaryOrange;

  static Color forCategory(WorkoutCategory category) {
    switch (category) {
      case WorkoutCategory.push:
        return push;
      case WorkoutCategory.pull:
        return pull;
      case WorkoutCategory.legs:
        return legs;
      case WorkoutCategory.rest:
        return restGrey;
    }
  }
}
