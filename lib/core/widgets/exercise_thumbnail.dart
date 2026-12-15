import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../theme/app_colors.dart';

class ExerciseThumbnail extends StatelessWidget {
  const ExerciseThumbnail({
    super.key,
    required this.assetPath,
    this.customPath,
    this.size = 48,
    this.borderRadius = 10,
  });

  final String assetPath;
  final String? customPath;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    Widget assetImg() => Image.asset(
      assetPath,
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/exercises/default_exercise.webp',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Icon(
          Icons.fitness_center,
          color: AppColors.secondaryBlue,
          size: size * 0.45,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: customPath == null || customPath!.isEmpty
          ? assetImg()
          : FutureBuilder<Directory>(
              future: getApplicationDocumentsDirectory(),
              builder: (_, snap) {
                if (!snap.hasData) return assetImg();
                final f = File(p.join(snap.data!.path, customPath!));
                if (!f.existsSync()) return assetImg();
                return Image.file(
                  f,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => assetImg(),
                );
              },
            ),
    );
  }
}
