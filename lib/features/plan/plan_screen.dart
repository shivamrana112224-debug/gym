import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/workout_template.dart';
import '../../data/seed/ppl_seed_data.dart';
import '../exercise_library/exercise_detail_screen.dart';
import '../exercise_library/exercise_library_screen.dart';
import 'manage_plans_screen.dart';
import 'widgets/plan_widgets.dart';

class PlanScreen extends ConsumerStatefulWidget {
  const PlanScreen({super.key});

  @override
  ConsumerState<PlanScreen> createState() => _PlanScreenState();
}

class _PlanScreenState extends ConsumerState<PlanScreen> {
  static const List<String> _shortDays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  int? _expandedTemplateId;
  bool _hasPlayedEntrance = false;
  Timer? _entranceTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _entranceTimer = Timer(const Duration(milliseconds: 500), () {
          if (mounted) setState(() => _hasPlayedEntrance = true);
        });
      }
    });
  }

  @override
  void dispose() {
    _entranceTimer?.cancel();
    super.dispose();
  }

  Widget _planIconBox({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.inputBackground,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(
              color: AppColors.primaryOrange.withValues(alpha: 0.45),
              width: 0.9,
            ),
          ),
          child: Icon(icon, size: 19, color: AppColors.primaryOrange),
        ),
      ),
    );
  }

  static String _anatomyForWeekday(int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return 'assets/muscles/push_chest.png';
      case DateTime.tuesday:
        return 'assets/muscles/pull_lats.png';
      case DateTime.wednesday:
        return 'assets/muscles/legs_quads.png';
      case DateTime.thursday:
        return 'assets/muscles/push_upper_chest.png';
      case DateTime.friday:
        return 'assets/muscles/pull_back.png';
      case DateTime.saturday:
        return 'assets/muscles/legs_glutes.png';
      default:
        return 'assets/muscles/rest_recovery.png';
    }
  }

  static Color _colorForMuscleTarget(String muscleGroup) {
    switch (muscleGroup) {
      case 'Chest':
        return AppColors.push;
      case 'Back/Lats':
        return AppColors.pull;
      case 'Quads':
      case 'Hamstrings':
        return AppColors.legs;
      case 'Side Delts':
      case 'Rear Delts':
        return AppColors.shouldersBlue;
      default:
        return AppColors.dropSet;
    }
  }

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(allTemplatesProvider);
    final activePlan = ref.watch(activePlanProvider).valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed header — never scrolls
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activePlan?.name ?? '6-Day PPL Plan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activePlan != null
                              ? '${activePlan.totalWorkoutDays} workout days · ${7 - activePlan.totalWorkoutDays} rest · ${activePlan.totalExercises} exercises · ${activePlan.totalSets} sets'
                              : '6 workout days · 1 rest day · 30 exercises · 80 sets',
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _planIconBox(
                    tooltip: 'Manage & Customize Plans',
                    icon: Icons.tune_rounded,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ManagePlansScreen(),
                        ),
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  _planIconBox(
                    tooltip: 'Exercise Library',
                    icon: Icons.menu_book_outlined,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ExerciseLibraryScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: templatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (templates) {
                  return CustomScrollView(
                    key: const PageStorageKey<String>('plan_scroll'),
                    slivers: [
                      SliverPersistentHeader(
                        floating: true,
                        delegate: _PlanHeroSliverDelegate(),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                        sliver: SliverList.builder(
                          itemCount: templates.length,
                          itemBuilder: (context, i) {
                            final t = templates[i];
                            return StaggeredFadeSlide(
                              index: i,
                              animate: !_hasPlayedEntrance,
                              child: _WorkoutDayCard(
                                template: t,
                                dayShort: _shortDays[t.weekday - 1],
                                anatomyAsset: _anatomyForWeekday(t.weekday),
                                isExpanded: _expandedTemplateId == t.id,
                                onToggle: () {
                                  setState(() {
                                    _expandedTemplateId =
                                        _expandedTemplateId == t.id
                                        ? null
                                        : t.id;
                                  });
                                },
                              ),
                            );
                          },
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Weekly Muscle Volume Reference',
                                style: TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.cardBackground,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.border,
                                    width: 0.8,
                                  ),
                                ),
                                child: Column(
                                  children: PplSeedData
                                      .originalWeeklyVolumeTargets
                                      .map(
                                        (item) => MuscleVolumeBar(
                                          muscleGroup: item.muscleGroup,
                                          plannedSets: item.plannedSets,
                                          maxSets: 14,
                                          note: item.note,
                                          color: _colorForMuscleTarget(
                                            item.muscleGroup,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                              const SizedBox(height: 14),
                              const Text(
                                'Original Training Notes',
                                style: TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.cardBackground,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.border,
                                    width: 0.8,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: PplSeedData.originalWorkoutNotes
                                      .map(
                                        (note) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 6,
                                          ),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              const Text(
                                                '• ',
                                                style: TextStyle(
                                                  color:
                                                      AppColors.primaryOrange,
                                                ),
                                              ),
                                              Expanded(
                                                child: Text(
                                                  note,
                                                  style: const TextStyle(
                                                    color:
                                                        AppColors.secondaryText,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanHeroSliverDelegate extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => 0;

  @override
  double get maxExtent => 128;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final t = (1.0 - shrinkOffset / maxExtent).clamp(0.0, 1.0);
    return ClipRect(
      child: Opacity(
        opacity: t,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: const WorkoutPlanHero(),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _PlanHeroSliverDelegate oldDelegate) => false;
}

class _WorkoutDayCard extends ConsumerWidget {
  const _WorkoutDayCard({
    required this.template,
    required this.dayShort,
    required this.anatomyAsset,
    required this.isExpanded,
    required this.onToggle,
  });

  final WorkoutTemplate template;
  final String dayShort;
  final String anatomyAsset;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exAsync = ref.watch(templateExercisesProvider(template.id));
    final items = exAsync.valueOrNull ?? [];
    final totalSets = items.fold<int>(0, (sum, e) => sum + e.prescribedSets);
    final catColor = AppColors.forCategory(template.category);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [catColor.withValues(alpha: 0.14), const Color(0xFF171717)],
          ),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: catColor.withValues(alpha: 0.42),
            width: 0.9,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: onToggle,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(width: 4, color: catColor),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(9),
                              child: Image.asset(
                                anatomyAsset,
                                width: 52,
                                height: 48,
                                fit: BoxFit.contain,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$dayShort — ${template.name}',
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    template.isRestDay
                                        ? 'Active Recovery · Light Walk'
                                        : template.subtitle,
                                    style: TextStyle(
                                      color: template.isRestDay
                                          ? AppColors.secondaryText
                                          : catColor,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!template.isRestDay)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.fitness_center,
                                          size: 12,
                                          color: catColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${items.length} Exercises',
                                          style: const TextStyle(
                                            color: AppColors.primaryText,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.layers_outlined,
                                          size: 12,
                                          color: catColor,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$totalSets Sets',
                                          style: const TextStyle(
                                            color: AppColors.primaryText,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(width: 6),
                            AnimatedRotation(
                              turns: isExpanded ? 0.5 : 0.0,
                              duration: AppMotion.effective(
                                context,
                                AppMotion.smallTransition,
                              ),
                              child: const Icon(
                                Icons.expand_more,
                                color: AppColors.secondaryText,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AnimatedSize(
              duration: AppMotion.effective(context, AppMotion.smallTransition),
              curve: AppMotion.easeOut,
              child: isExpanded
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                      child: Column(
                        children: [
                          const Divider(height: 1, color: AppColors.border),
                          const SizedBox(height: 8),
                          if (template.isRestDay)
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Rest & light walking recovery day.',
                                style: TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                            )
                          else
                            ...items.map((item) {
                              final ex = item.exercise;
                              return InkWell(
                                onTap: ex == null
                                    ? null
                                    : () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ExerciseDetailScreen(
                                                  exerciseId: ex.id,
                                                ),
                                          ),
                                        );
                                      },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 6,
                                  ),
                                  child: Row(
                                    children: [
                                      Hero(
                                        tag: 'plan_ex_${ex?.id ?? item.id}',
                                        child: ExerciseThumbnail(
                                          assetPath: ex?.assetPath ?? '',
                                          size: 42,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              ex?.name ?? '',
                                              style: const TextStyle(
                                                color: AppColors.primaryText,
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            Text(
                                              '${item.prescribedSets} sets × ${item.repRangeLabel} · Rest ${item.restReference}',
                                              style: const TextStyle(
                                                color: AppColors.secondaryText,
                                                fontSize: 11,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (item.dropSetEligible)
                                        CategoryBadge.dropSet(),
                                    ],
                                  ),
                                ),
                              );
                            }),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}
