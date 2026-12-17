import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/workout_template.dart';
import '../../data/seed/ppl_seed_data.dart';
import '../exercise_library/exercise_detail_screen.dart';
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

  Future<void> _showMuscleVolumeSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.65,
        minChildSize: 0.4,
        maxChildSize: 0.9,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Weekly Muscle Volume',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: PplSeedData.originalWeeklyVolumeTargets
                      .map(
                        (item) => MuscleVolumeBar(
                          muscleGroup: item.muscleGroup,
                          plannedSets: item.plannedSets,
                          maxSets: 14,
                          note: item.note,
                          color: _colorForMuscleTarget(item.muscleGroup),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showTrainingNotesSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Training Notes',
                      style: TextStyle(
                        color: AppColors.primaryText,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.secondaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  children: PplSeedData.originalWorkoutNotes
                      .map(
                        (note) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppColors.primaryOrange,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  note,
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 13.5,
                                    height: 1.4,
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
    );
  }

  Future<void> _showWorkoutDetailsSheet(
    BuildContext context,
    WorkoutTemplate template,
    String dayShort,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: template.isRestDay ? 0.38 : 0.85,
        minChildSize: 0.32,
        maxChildSize: 0.94,
        expand: false,
        builder: (ctx, scrollController) => Consumer(
          builder: (context, ref, _) {
            final exAsync = ref.watch(templateExercisesProvider(template.id));
            final items = exAsync.valueOrNull ?? [];
            final totalSets = items.fold<int>(
              0,
              (sum, e) => sum + e.prescribedSets,
            );

            return Container(
              decoration: const BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$dayShort — ${template.name}',
                              style: const TextStyle(
                                color: AppColors.primaryText,
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              template.isRestDay
                                  ? 'Active Recovery & Light Walking'
                                  : '${items.length} Exercises · $totalSets Sets',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(
                          Icons.close_rounded,
                          color: AppColors.secondaryText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: template.isRestDay
                        ? ListView(
                            controller: scrollController,
                            children: const [
                              Text(
                                'Rest & light walking recovery day. Prioritize sleep, hydration, and light mobility work.',
                                style: TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 13.5,
                                  height: 1.45,
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final item = items[i];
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
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.inputBackground,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: AppColors.border,
                                      width: 0.75,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      ExerciseThumbnail(
                                        assetPath: ex?.assetPath ?? '',
                                        size: 44,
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
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Wrap(
                                              spacing: 6,
                                              crossAxisAlignment:
                                                  WrapCrossAlignment.center,
                                              children: [
                                                Text(
                                                  '${item.prescribedSets} sets × ${item.repRangeLabel} · ${item.restReference}',
                                                  style: const TextStyle(
                                                    color:
                                                        AppColors.secondaryText,
                                                    fontSize: 11.5,
                                                  ),
                                                ),
                                                if (item.dropSetEligible)
                                                  CategoryBadge.dropSet(),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.mutedText,
                                        size: 18,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final templatesAsync = ref.watch(allTemplatesProvider);
    final activePlan = ref.watch(activePlanProvider).valueOrNull;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fixed Compact Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'My Workout Plan',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              activePlan != null
                                  ? '${activePlan.totalWorkoutDays}-Day PPL · ${activePlan.totalExercises} exercises · ${activePlan.totalSets} sets'
                                  : '6-Day PPL · 30 exercises · 80 sets',
                              style: const TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppIconButton(
                        tooltip: 'Manage & Customize Plans',
                        icon: Icons.tune_rounded,
                        color: AppColors.primaryOrange,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ManagePlansScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _QuickPlanActionCard(
                          icon: Icons.bar_chart_rounded,
                          label: 'Muscle Volume',
                          onTap: () => _showMuscleVolumeSheet(context),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuickPlanActionCard(
                          icon: Icons.menu_book_outlined,
                          label: 'Training Notes',
                          onTap: () => _showTrainingNotesSheet(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'Weekly Schedule',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            Expanded(
              child: templatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (templates) => ListView.builder(
                  key: const PageStorageKey<String>('plan_scroll'),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: templates.length,
                  itemBuilder: (context, i) {
                    final t = templates[i];
                    final dayShort = _shortDays[t.weekday - 1];
                    return StaggeredFadeSlide(
                      index: i,
                      animate: !_hasPlayedEntrance,
                      child: _WorkoutDayCard(
                        template: t,
                        dayShort: dayShort,
                        anatomyAsset: _anatomyForWeekday(t.weekday),
                        onTap: () =>
                            _showWorkoutDetailsSheet(context, t, dayShort),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickPlanActionCard extends StatelessWidget {
  const _QuickPlanActionCard({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 0.85),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: AppColors.primaryOrange),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.secondaryText,
            ),
          ],
        ),
      ),
    );
  }
}

class _WorkoutDayCard extends ConsumerWidget {
  const _WorkoutDayCard({
    required this.template,
    required this.dayShort,
    required this.anatomyAsset,
    required this.onTap,
  });

  final WorkoutTemplate template;
  final String dayShort;
  final String anatomyAsset;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final exAsync = ref.watch(templateExercisesProvider(template.id));
    final items = exAsync.valueOrNull ?? [];
    final totalSets = items.fold<int>(0, (sum, e) => sum + e.prescribedSets);
    final catColor = AppColors.forCategory(template.category);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 0.85),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: catColor),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: Image.asset(
                            anatomyAsset,
                            width: 46,
                            height: 44,
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$dayShort — ${template.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                template.isRestDay
                                    ? 'Active Recovery'
                                    : template.targetMuscles,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: template.isRestDay
                                      ? AppColors.secondaryText
                                      : catColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!template.isRestDay)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.fitness_center,
                                      size: 11.5,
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
                                const SizedBox(height: 2),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.layers_outlined,
                                      size: 11.5,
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
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.secondaryText,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
