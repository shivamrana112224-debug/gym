import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

class ExerciseHeroImage extends StatelessWidget {
  const ExerciseHeroImage({
    super.key,
    required this.thumbnailAssetPath,
    this.maxHeight = 205,
  });

  final String thumbnailAssetPath;
  final double maxHeight;

  String get _heroAssetPath {
    if (thumbnailAssetPath.startsWith('assets/exercises/')) {
      return thumbnailAssetPath.replaceFirst(
        'assets/exercises/',
        'assets/exercises/heroes/',
      );
    }
    return thumbnailAssetPath;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: AppColors.background,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: ShaderMask(
            shaderCallback: (rect) {
              return const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Colors.transparent,
                  Colors.white,
                  Colors.white,
                  Colors.transparent,
                ],
                stops: [0.0, 0.14, 0.86, 1.0],
              ).createShader(rect);
            },
            blendMode: BlendMode.dstIn,
            child: ShaderMask(
              shaderCallback: (rect) {
                return const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.white, Colors.white, Colors.transparent],
                  stops: [0.0, 0.78, 1.0],
                ).createShader(rect);
              },
              blendMode: BlendMode.dstIn,
              child: Image.asset(
                _heroAssetPath,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => Image.asset(
                  'assets/exercises/heroes/default_exercise.webp',
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Image.asset(
                    thumbnailAssetPath,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Icon(
                      Icons.fitness_center,
                      size: 56,
                      color: AppColors.primaryOrange,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
