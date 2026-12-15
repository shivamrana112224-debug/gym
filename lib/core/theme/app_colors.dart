import 'package:flutter/material.dart';

import '../../data/models/enums.dart';

class AppColors {
  AppColors._();

  static const Color background = Color(0xFF101010);
  static const Color secondaryBackground = Color(0xFF171717);
  static const Color cardBackground = Color(0xFF222222);
  static const Color inputBackground = Color(0xFF191919);
  static const Color whiteSurface = Color(0xFFF5F5F5);
  static const Color primaryText = Color(0xFFFFFFFF);
  static const Color secondaryText = Color(0xFFA1A1AA);
  static const Color border = Color(0xFF363636);

  // Semantic accents
  static const Color primaryOrange = Color(0xFFFF7900);
  static const Color success = Color(0xFF22C55E);
  static const Color limeAccent = Color(0xFFA3E635);
  static const Color warningAmber = Color(0xFFFBBF24);
  static const Color dropSet = Color(0xFFA855F7);
  static const Color redAccent = Color(0xFFFF5252);
  static const Color shouldersBlue = Color(0xFF2196F3);

  // Nutrition accents
  static const Color protein = Color(0xFF22C55E);
  static const Color carbs = Color(0xFFFFC107);
  static const Color fats = Color(0xFFA855F7);
  static const Color water = Color(0xFF38BDF8);

  // Category & Calendar accents
  static const Color push = Color(0xFFFF5252); // Red
  static const Color pull = Color(0xFF22C55E); // Green
  static const Color legs = Color(0xFFFFC107); // Yellow
  static const Color partialAmber = Color(
    0xFFFF7900,
  ); // Orange (distinct from Legs)
  static const Color restGrey = Color(0xFF9CA3AF); // Gray

  // Aliases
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
