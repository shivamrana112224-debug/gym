import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/enums.dart';
import '../../data/models/nutrition_models.dart';
import '../../data/models/workout_session.dart';
import '../../data/models/workout_template.dart';
import '../../data/repositories/analytics_repository.dart';
import '../../data/repositories/body_progress_repository.dart';
import '../body/widgets/body_entry_sheets.dart';
import '../history/session_detail_screen.dart';
import '../reports/weekly_report_screen.dart';
import '../settings/settings_screen.dart';
import '../workout/daily_workout_screen.dart';
import '../workout/exercise_logging_screen.dart';

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  static const List<String> _dayLabels = [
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

  String _heroAssetForCategory(WorkoutCategory category) {
    switch (category) {
      case WorkoutCategory.push:
        return 'assets/heroes/today_athlete_hero.png';
      case WorkoutCategory.pull:
        return 'assets/heroes/lat_pulldown_hero.png';
      case WorkoutCategory.legs:
        return 'assets/heroes/legs_hero.webp';
      case WorkoutCategory.rest:
        return 'assets/muscles/rest_recovery.png';
    }
  }

  Future<void> _openSession(
    BuildContext context,
    WorkoutTemplate template,
    String dateYmd,
    WorkoutSession? existing,
  ) async {
    final isCompleted =
        existing != null &&
        (existing.status == SessionStatus.completed ||
            existing.status == SessionStatus.partial);
    if (isCompleted) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => SessionDetailScreen(sessionId: existing.id!),
        ),
      );
      return;
    }

    final repo = ref.read(workoutRepositoryProvider);
    final active = await repo.startOrResumeSession(
      templateId: template.id,
      workoutDate: dateYmd,
    );
    ref.read(workoutDataVersionProvider.notifier).state++;
    if (!context.mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DailyWorkoutScreen(sessionId: active.id!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final selectedWeekday = ref.watch(selectedWeekdayProvider);
    final templatesAsync = ref.watch(allTemplatesProvider);
    final sessionsAsync = ref.watch(allSessionsProvider);
    final activeAsync = ref.watch(activeInProgressSessionProvider);

    final weekStart = AnalyticsRepository.startOfWeek(now);
    final selectedDate = weekStart.add(Duration(days: selectedWeekday - 1));
    final selectedDateYmd = AnalyticsRepository.formatYmd(selectedDate);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Fixed top header â€” never scrolls away
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 6),
              child: _buildHeader(context, now, selectedDate, selectedWeekday),
            ),
            Expanded(
              child: templatesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error loading plan: $e')),
                data: (templates) {
                  final template = templates.firstWhere(
                    (t) => t.weekday == selectedWeekday,
                    orElse: () => templates.first,
                  );
                  final sessions = sessionsAsync.valueOrNull ?? [];
                  final activeSession = activeAsync.valueOrNull;

                  final matchingSession = sessions
                      .where(
                        (s) =>
                            s.workoutDate == selectedDateYmd &&
                            s.templateId == template.id,
                      )
                      .firstOrNull;

                  final exAsync = ref.watch(
                    templateExercisesProvider(template.id),
                  );
                  final templateExercises = exAsync.valueOrNull ?? [];
                  final plannedSets = templateExercises.fold<int>(
                    0,
                    (sum, e) => sum + e.prescribedSets,
                  );
                  final completedSets =
                      matchingSession?.totalCompletedSets ?? 0;
                  final totalSets =
                      matchingSession?.totalPrescribedSets ?? plannedSets;
                  final ratio = totalSets > 0
                      ? (completedSets / totalSets).clamp(0.0, 1.0)
                      : 0.0;

                  final isCompleted =
                      matchingSession != null &&
                      (matchingSession.status == SessionStatus.completed ||
                          matchingSession.status == SessionStatus.partial);
                  final isInProgress =
                      matchingSession != null &&
                      matchingSession.status == SessionStatus.inProgress;
                  final nutritionAsync = ref.watch(
                    dailyNutritionSummaryProvider,
                  );

                  return RefreshIndicator(
                    color: AppColors.primaryOrange,
                    onRefresh: () async {
                      ref.read(workoutDataVersionProvider.notifier).state++;
                      ref.read(nutritionDataVersionProvider.notifier).state++;
                    },
                    child: CustomScrollView(
                      key: const PageStorageKey<String>('today_scroll'),
                      slivers: [
                        if (activeSession != null &&
                            activeSession.id != matchingSession?.id)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                            sliver: SliverToBoxAdapter(
                              child: _buildResumeBanner(context, activeSession),
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                          sliver: SliverToBoxAdapter(
                            child: template.isRestDay
                                ? _buildRestDayHero(context, template)
                                : _buildHeroCard(
                                    context: context,
                                    template: template,
                                    heroAsset: _heroAssetForCategory(
                                      template.category,
                                    ),
                                    exerciseCount: templateExercises.length,
                                    plannedSets: plannedSets,
                                    completedSets: completedSets,
                                    totalSets: totalSets,
                                    ratio: ratio,
                                    isCompleted: isCompleted,
                                    isInProgress: isInProgress,
                                    hasSession: matchingSession != null,
                                    sessionStatus: matchingSession?.status,
                                    onAction: () => _openSession(
                                      context,
                                      template,
                                      selectedDateYmd,
                                      matchingSession,
                                    ),
                                  ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          sliver: SliverToBoxAdapter(
                            child: _buildWeeklyCalendar(
                              context,
                              ref,
                              templates,
                              sessions,
                              weekStart,
                              selectedWeekday,
                              now.weekday,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                          sliver: SliverToBoxAdapter(
                            child: _buildNutritionWaterRow(
                              context,
                              ref,
                              nutritionAsync.valueOrNull,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          sliver: SliverToBoxAdapter(
                            child: _buildBodySummaryCard(context, ref),
                          ),
                        ),
                        if (!template.isRestDay) ...[
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            sliver: SliverToBoxAdapter(
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      "Today's Exercises (${templateExercises.length})",
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: AppColors.primaryText,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => _openSession(
                                      context,
                                      template,
                                      selectedDateYmd,
                                      matchingSession,
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                    child: const Padding(
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 2,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'See All',
                                            style: TextStyle(
                                              color: AppColors.primaryOrange,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          SizedBox(width: 3),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 14,
                                            color: AppColors.primaryOrange,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                            sliver: SliverList.builder(
                              itemCount: templateExercises.length,
                              itemBuilder: (context, i) {
                                final item = templateExercises[i];
                                final ex = item.exercise;
                                final se = matchingSession?.exercises
                                    .where(
                                      (e) => e.exerciseId == item.exerciseId,
                                    )
                                    .firstOrNull;
                                final doneCount = se?.completedSetsCount ?? 0;
                                final isDone = se?.isExerciseCompleted ?? false;

                                return StaggeredFadeSlide(
                                  index: i,
                                  animate: !_hasPlayedEntrance,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: InkWell(
                                      onTap: () async {
                                        final repo = ref.read(
                                          workoutRepositoryProvider,
                                        );
                                        final active = await repo
                                            .startOrResumeSession(
                                              templateId: template.id,
                                              workoutDate: selectedDateYmd,
                                            );
                                        ref
                                            .read(
                                              workoutDataVersionProvider
                                                  .notifier,
                                            )
                                            .state++;
                                        if (!context.mounted) return;
                                        Navigator.of(context).push(
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                ExerciseLoggingScreen(
                                                  sessionId: active.id!,
                                                  initialExerciseIndex: i,
                                                ),
                                          ),
                                        );
                                      },
                                      borderRadius: BorderRadius.circular(12),
                                      child: Container(
                                        constraints: const BoxConstraints(
                                          minHeight: 66,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.cardBackground,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isDone
                                                ? AppColors.success.withValues(
                                                    alpha: 0.45,
                                                  )
                                                : AppColors.border,
                                            width: 0.75,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Hero(
                                              tag:
                                                  'exercise_hero_${ex?.id ?? i}',
                                              child: ExerciseThumbnail(
                                                assetPath: ex?.assetPath ?? '',
                                                size: 48,
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.center,
                                                children: [
                                                  Text(
                                                    ex?.name ?? '',
                                                    style: const TextStyle(
                                                      color:
                                                          AppColors.primaryText,
                                                      fontSize: 15,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 2),
                                                  Wrap(
                                                    spacing: 6,
                                                    crossAxisAlignment:
                                                        WrapCrossAlignment
                                                            .center,
                                                    children: [
                                                      Text(
                                                        '${item.prescribedSets} sets Ã— ${item.repRangeLabel}',
                                                        style: const TextStyle(
                                                          color: AppColors
                                                              .secondaryText,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                      if (item.dropSetEligible)
                                                        CategoryBadge.dropSet(),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),
                                            Container(
                                              margin: const EdgeInsets.only(
                                                right: 8,
                                              ),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: isDone
                                                    ? AppColors.success
                                                          .withValues(
                                                            alpha: 0.16,
                                                          )
                                                    : AppColors.inputBackground,
                                                borderRadius:
                                                    BorderRadius.circular(14),
                                                border: Border.all(
                                                  color: isDone
                                                      ? AppColors.success
                                                            .withValues(
                                                              alpha: 0.45,
                                                            )
                                                      : AppColors.border,
                                                  width: 0.8,
                                                ),
                                              ),
                                              child: Text(
                                                '$doneCount/${item.prescribedSets}',
                                                style: TextStyle(
                                                  color: isDone
                                                      ? AppColors.success
                                                      : (doneCount > 0
                                                            ? AppColors
                                                                  .limeAccent
                                                            : AppColors
                                                                  .primaryText),
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            Icon(
                                              isDone
                                                  ? Icons.check_circle
                                                  : Icons.chevron_right,
                                              size: 20,
                                              color: isDone
                                                  ? AppColors.success
                                                  : AppColors.secondaryText,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  Widget _buildHeader(
    BuildContext context,
    DateTime now,
    DateTime selectedDate,
    int selectedWeekday,
  ) {
    final isToday = selectedWeekday == now.weekday;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greetingForHour(now.hour),
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 1),
              const Text(
                'Shivam ðŸ’ª',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 25,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                isToday
                    ? 'Stay consistent. Build stronger. ðŸ’ª'
                    : DateFormat('EEEE Â· MMM d, yyyy').format(selectedDate),
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        _headerIconBox(
          tooltip: 'Weekly Report',
          icon: Icons.bar_chart_rounded,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const WeeklyReportScreen()),
            );
          },
        ),
        const SizedBox(width: 8),
        _headerIconBox(
          tooltip: 'Settings & Backup',
          icon: Icons.settings_outlined,
          onTap: () {
            Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
          },
        ),
      ],
    );
  }

  Widget _headerIconBox({
    required String tooltip,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border, width: 0.85),
          ),
          child: Icon(icon, size: 20, color: AppColors.primaryText),
        ),
      ),
    );
  }

  Widget _buildResumeBanner(BuildContext context, WorkoutSession active) {
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DailyWorkoutScreen(sessionId: active.id!),
          ),
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.warningAmber.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.warningAmber.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.play_circle_outline,
              color: AppColors.warningAmber,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Unfinished ${active.template?.name ?? 'Workout'} (${active.workoutDate}) â€¢ ${active.totalCompletedSets}/${active.totalPrescribedSets} sets',
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.chevron_right,
              color: AppColors.warningAmber,
              size: 18,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRestDayHero(BuildContext context, WorkoutTemplate template) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.asset(
              'assets/muscles/rest_recovery.png',
              width: 56,
              height: 56,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  template.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 3),
                const Text(
                  'Scheduled recovery day. Prioritize sleep, hydration, and light walking.',
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCard({
    required BuildContext context,
    required WorkoutTemplate template,
    required String heroAsset,
    required int exerciseCount,
    required int plannedSets,
    required int completedSets,
    required int totalSets,
    required double ratio,
    required bool isCompleted,
    required bool isInProgress,
    required bool hasSession,
    required SessionStatus? sessionStatus,
    required VoidCallback onAction,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final percent = (ratio * 100).round();
    final setTotal = hasSession ? totalSets : plannedSets;
    final ctaLabel = isCompleted
        ? 'View Session Details'
        : (isInProgress ? 'Continue Workout' : 'Start Workout');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F2229), AppColors.cardBackground],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border, width: 0.85),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 128,
            width: double.infinity,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: -14,
                  top: -8,
                  bottom: -6,
                  width: screenWidth * 0.56,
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
                        stops: [0.0, 0.35, 0.94, 1.0],
                      ).createShader(rect);
                    },
                    blendMode: BlendMode.dstIn,
                    child: ShaderMask(
                      shaderCallback: (rect) {
                        return const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                          stops: [0.0, 0.72, 1.0],
                        ).createShader(rect);
                      },
                      blendMode: BlendMode.dstIn,
                      child: Image.asset(
                        heroAsset,
                        fit: BoxFit.cover,
                        alignment: Alignment.topCenter,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.only(right: screenWidth * 0.32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.elevatedSurface.withValues(
                            alpha: 0.9,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.border,
                            width: 0.75,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.fitness_center_rounded,
                              size: 12,
                              color: AppColors.primaryOrange,
                            ),
                            SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                "Today's Workout",
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        template.name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.6,
                          height: 1.05,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        template.targetMuscles,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _heroStatBox(
                Icons.fitness_center_rounded,
                '$exerciseCount',
                'Exercises',
              ),
              const SizedBox(width: 6),
              _heroStatBox(
                Icons.layers_rounded,
                hasSession ? '$completedSets/$totalSets' : '$plannedSets',
                'Sets',
              ),
              const SizedBox(width: 6),
              _heroStatBox(
                Icons.schedule_rounded,
                template.estimatedDurationLabel.replaceAll(' min', ''),
                'Min',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  isCompleted
                      ? (sessionStatus == SessionStatus.completed
                            ? 'Workout Completed'
                            : 'Partially Completed')
                      : 'Workout Progress',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isCompleted
                        ? AppColors.success
                        : AppColors.primaryText,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$completedSets / $setTotal Sets ($percent%)',
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
            duration: AppMotion.effective(context, AppMotion.smallTransition),
            curve: AppMotion.easeOut,
            builder: (_, val, __) => ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: val,
                minHeight: 6,
                backgroundColor: AppColors.elevatedSurface,
                valueColor: AlwaysStoppedAnimation<Color>(
                  isCompleted ? AppColors.success : AppColors.primaryOrange,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          PrimaryBlueButton(
            label: ctaLabel,
            icon: isCompleted
                ? Icons.check_circle_outline
                : Icons.play_arrow_rounded,
            height: 48,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }

  Widget _heroStatBox(IconData icon, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        decoration: BoxDecoration(
          color: AppColors.inputBackground.withValues(alpha: 0.92),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border, width: 0.75),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: AppColors.primaryOrange),
            const SizedBox(width: 5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                      height: 1.1,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWeeklyCalendar(
    BuildContext context,
    WidgetRef ref,
    List<WorkoutTemplate> templates,
    List<WorkoutSession> sessions,
    DateTime weekStart,
    int selectedWeekday,
    int todayWeekday,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'This Week â€” PPL (6 Days)',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            InkWell(
              onTap: () => ref.read(bottomTabIndexProvider.notifier).state = 5,
              borderRadius: BorderRadius.circular(8),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Plan',
                      style: TextStyle(
                        color: AppColors.primaryOrange,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 3),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 13,
                      color: AppColors.primaryOrange,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: List.generate(7, (index) {
            final weekday = index + 1;
            final t = templates.firstWhere((e) => e.weekday == weekday);
            final dayDate = weekStart.add(Duration(days: index));
            final ymd = AnalyticsRepository.formatYmd(dayDate);
            final s = sessions
                .where((item) => item.workoutDate == ymd)
                .firstOrNull;

            final isSelected = weekday == selectedWeekday;
            final isToday = weekday == todayWeekday;
            final catColor = AppColors.forCategory(t.category);
            final isDone = s != null && s.status == SessionStatus.completed;
            final shortCat = t.isRestDay ? 'Rest' : t.category.label;

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index < 6 ? 5 : 0),
                child: GestureDetector(
                  onTap: () {
                    ref.read(selectedWeekdayProvider.notifier).state = weekday;
                  },
                  child: AnimatedContainer(
                    duration: AppMotion.effective(
                      context,
                      AppMotion.smallTransition,
                    ),
                    curve: AppMotion.easeOut,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.elevatedSurface
                          : AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? AppColors.primaryOrange
                            : AppColors.border,
                        width: isSelected ? 1.4 : 0.75,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _dayLabels[index],
                          style: TextStyle(
                            color: isToday || isSelected
                                ? AppColors.primaryText
                                : AppColors.secondaryText,
                            fontSize: 11,
                            fontWeight: isToday || isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: isDone
                                ? AppColors.success
                                : (isSelected
                                      ? AppColors.primaryOrange
                                      : Colors.transparent),
                            shape: BoxShape.circle,
                          ),
                          child: Center(
                            child: Icon(
                              isDone
                                  ? Icons.check_rounded
                                  : (t.isRestDay
                                        ? Icons.hotel_rounded
                                        : Icons.fitness_center_rounded),
                              size: isDone ? 14 : 15,
                              color: isDone || isSelected
                                  ? Colors.white
                                  : catColor,
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          shortCat,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isSelected
                                ? AppColors.primaryText
                                : AppColors.mutedText,
                            fontSize: 10,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildNutritionWaterRow(
    BuildContext context,
    WidgetRef ref,
    DailyNutritionSummary? summary,
  ) {
    final calConsumed = (summary?.totalCalories ?? 0).round();
    final calTarget = (summary?.goal.caloriesTarget ?? 2400).round();
    final calProgress = calTarget > 0
        ? (calConsumed / calTarget).clamp(0.0, 1.0)
        : 0.0;

    final pro = (summary?.totalProtein ?? 0).round();
    final proTarget = (summary?.goal.proteinTarget ?? 125).round();
    final carb = (summary?.totalCarbs ?? 0).round();
    final carbTarget = (summary?.goal.carbsTarget ?? 318).round();
    final fat = (summary?.totalFats ?? 0).round();
    final fatTarget = (summary?.goal.fatsTarget ?? 70).round();

    final waterMl = summary?.totalWaterMl ?? 0;
    final waterTarget = summary?.goal.waterMlTarget ?? 3000;
    final waterProgress = waterTarget > 0
        ? (waterMl / waterTarget).clamp(0.0, 1.0)
        : 0.0;

    void goToNutrition() => ref.read(bottomTabIndexProvider.notifier).state = 2;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 3,
            child: InkWell(
              onTap: goToNutrition,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.primaryOrange.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Icon(
                            Icons.restaurant_rounded,
                            size: 13,
                            color: AppColors.primaryOrange,
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Expanded(
                          child: Text(
                            'Nutrition',
                            style: TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.mutedText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        SizedBox(
                          width: 64,
                          height: 64,
                          child: CustomPaint(
                            painter: _HomeCalorieRingPainter(
                              progress: calProgress,
                              color: calConsumed > calTarget
                                  ? AppColors.error
                                  : AppColors.primaryOrange,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    NumberFormat('#,###').format(calConsumed),
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      height: 1.05,
                                    ),
                                  ),
                                  Text(
                                    '/${NumberFormat('#,###').format(calTarget)}',
                                    style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _miniMacroRow(
                                'Protein',
                                '$pro/$proTarget g',
                                AppColors.protein,
                              ),
                              const SizedBox(height: 5),
                              _miniMacroRow(
                                'Carbs',
                                '$carb/$carbTarget g',
                                AppColors.carbs,
                              ),
                              const SizedBox(height: 5),
                              _miniMacroRow(
                                'Fats',
                                '$fat/$fatTarget g',
                                AppColors.fats,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: InkWell(
              onTap: goToNutrition,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border, width: 0.8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: AppColors.water.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Icon(
                            Icons.water_drop_rounded,
                            size: 13,
                            color: AppColors.water,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            'Water',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: AppColors.primaryText,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.mutedText,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                NumberFormat('#,###').format(waterMl),
                                style: const TextStyle(
                                  color: AppColors.primaryText,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  height: 1.0,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '/ ${NumberFormat('#,###').format(waterTarget)} ml',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppColors.secondaryText,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.local_drink_rounded,
                          size: 26,
                          color: AppColors.water.withValues(alpha: 0.85),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: waterProgress,
                        minHeight: 5,
                        backgroundColor: AppColors.elevatedSurface,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.water,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBodySummaryCard(BuildContext context, WidgetRef ref) {
    final weightLogs = ref.watch(bodyWeightLogsProvider).valueOrNull ?? [];
    final records = ref.watch(bodyMeasurementRecordsProvider).valueOrNull ?? [];
    final settings =
        ref.watch(bodySettingsProvider).valueOrNull ?? const <String, String>{};
    final weightUnit = (settings['body_weight_unit'] == 'lbs') ? 'lbs' : 'kg';

    final latest = weightLogs.isNotEmpty ? weightLogs.first : null;
    final prev = weightLogs.length > 1 ? weightLogs[1] : null;
    final diffKg = (latest != null && prev != null)
        ? latest.weightKg - prev.weightKg
        : null;
    final lastMeasDate = records.isNotEmpty ? records.first.dateYmd : null;

    String fmtWeight(double kg) {
      final v = weightUnit == 'lbs' ? kg * 2.20462262 : kg;
      return '${v.toStringAsFixed(1)} $weightUnit';
    }

    return InkWell(
      onTap: () => ref.read(bottomTabIndexProvider.notifier).state = 4,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: AppColors.primaryOrange.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.accessibility_new_rounded,
                size: 18,
                color: AppColors.primaryOrange,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Body',
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (diffKg != null) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${diffKg >= 0 ? '+' : ''}${fmtWeight(diffKg)}',
                          style: const TextStyle(
                            color: AppColors.secondaryOrange,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  Text(
                    latest != null
                        ? '${fmtWeight(latest.weightKg)}${lastMeasDate != null ? ' · Meas: $lastMeasDate' : ''}'
                        : (lastMeasDate != null
                              ? 'Last measure: $lastMeasDate'
                              : 'Tap to log weight & measurements'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.secondaryText,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: () => showLogBodyWeightSheet(
                context: context,
                ref: ref,
                weightLogs: weightLogs,
                preferredWeightUnit: weightUnit,
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                foregroundColor: AppColors.primaryOrange,
                side: BorderSide(
                  color: AppColors.primaryOrange.withValues(alpha: 0.45),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'Log Weight',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniMacroRow(String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _HomeCalorieRingPainter extends CustomPainter {
  const _HomeCalorieRingPainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4;
    const stroke = 6.5;

    final trackPaint = Paint()
      ..color = AppColors.elevatedSurface
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _HomeCalorieRingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
