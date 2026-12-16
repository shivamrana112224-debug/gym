import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/common_widgets.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../../data/models/workout_template.dart';
import '../../data/repositories/analytics_repository.dart';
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
            // Fixed top header — never scrolls away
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

                  final screenHeight = MediaQuery.of(context).size.height;
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final heroMaxHeight =
                      (screenHeight * 0.43).clamp(312.0, 348.0) +
                      ((textScale - 1.0).clamp(0.0, 0.5) * 44);
                  final heroMinHeight =
                      112.0 + ((textScale - 1.0).clamp(0.0, 0.5) * 20);

                  return RefreshIndicator(
                    color: AppColors.primaryOrange,
                    onRefresh: () async {
                      ref.read(workoutDataVersionProvider.notifier).state++;
                    },
                    child: CustomScrollView(
                      key: const PageStorageKey<String>('today_scroll'),
                      slivers: [
                        if (activeSession != null &&
                            activeSession.id != matchingSession?.id)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                            sliver: SliverToBoxAdapter(
                              child: _buildResumeBanner(context, activeSession),
                            ),
                          ),
                        if (template.isRestDay)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                            sliver: SliverToBoxAdapter(
                              child: _buildRestDayHero(context, template),
                            ),
                          )
                        else
                          SliverPersistentHeader(
                            pinned: true,
                            delegate: _TodayHeroSliverDelegate(
                              minExtentHeight: heroMinHeight,
                              maxExtentHeight: heroMaxHeight,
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
                        SliverPersistentHeader(
                          pinned: true,
                          delegate: _WeeklyCalendarSliverDelegate(
                            extent:
                                138 + ((textScale - 1.0).clamp(0.0, 0.5) * 18),
                            child: Container(
                              color: AppColors.background,
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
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
                        ),
                        if (!template.isRestDay) ...[
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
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
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.inputBackground,
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(
                                          color: AppColors.border,
                                          width: 0.8,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.layers_outlined,
                                            size: 13,
                                            color: AppColors.primaryOrange,
                                          ),
                                          const SizedBox(width: 5),
                                          Flexible(
                                            child: Text(
                                              template.subtitle,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppColors.secondaryText,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                              ),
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
                                                        '${item.prescribedSets} sets × ${item.repRangeLabel}',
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

  Widget _buildHeader(
    BuildContext context,
    DateTime now,
    DateTime selectedDate,
    int selectedWeekday,
  ) {
    final isToday = selectedWeekday == now.weekday;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isToday ? 'Today' : DateFormat('EEEE').format(selectedDate),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              Text(
                DateFormat('EEE, MMM d, yyyy').format(selectedDate),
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
        borderRadius: BorderRadius.circular(11),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: AppColors.inputBackground,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: AppColors.border, width: 0.9),
          ),
          child: Icon(icon, size: 20, color: AppColors.primaryOrange),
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
                'Unfinished ${active.template?.name ?? 'Workout'} (${active.workoutDate}) • ${active.totalCompletedSets}/${active.totalPrescribedSets} sets',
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

  Widget _buildWeeklyCalendar(
    BuildContext context,
    WidgetRef ref,
    List<WorkoutTemplate> templates,
    List<WorkoutSession> sessions,
    DateTime weekStart,
    int selectedWeekday,
    int todayWeekday,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.secondaryBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.75),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    Icon(
                      Icons.calendar_month_outlined,
                      size: 15,
                      color: AppColors.primaryOrange,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'This Week — PPL (6 Days)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8),
              Text(
                'Tap day',
                style: TextStyle(color: AppColors.secondaryText, fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
              final isPartial = s != null && s.status == SessionStatus.partial;

              return Expanded(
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
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? AppColors.primaryOrange.withValues(alpha: 0.16)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      border: isSelected
                          ? Border.all(
                              color: AppColors.primaryOrange.withValues(
                                alpha: 0.45,
                              ),
                              width: 0.85,
                            )
                          : null,
                    ),
                    child: Column(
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
                        const SizedBox(height: 4),
                        AnimatedScale(
                          scale: isSelected ? 1.12 : 1.0,
                          duration: AppMotion.effective(
                            context,
                            AppMotion.smallTransition,
                          ),
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: isDone
                                  ? AppColors.success
                                  : (isSelected
                                        ? AppColors.primaryOrange
                                        : AppColors.cardBackground),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: isDone
                                  ? const Icon(
                                      Icons.check,
                                      size: 13,
                                      color: Colors.white,
                                    )
                                  : (t.isRestDay
                                        ? const Icon(
                                            Icons.bedtime_outlined,
                                            size: 11,
                                            color: AppColors.secondaryText,
                                          )
                                        : Container(
                                            width: 6,
                                            height: 6,
                                            decoration: BoxDecoration(
                                              color: isPartial
                                                  ? AppColors.warningAmber
                                                  : (isSelected
                                                        ? Colors.white
                                                        : catColor),
                                              shape: BoxShape.circle,
                                            ),
                                          )),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 5),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 2,
            children: [
              _legendDot('Push', AppColors.push),
              _legendDot('Pull', AppColors.pull),
              _legendDot('Legs', AppColors.legs),
              _legendDot('Partial', AppColors.primaryOrange),
              _legendDot('Rest', AppColors.restGrey),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 5,
          height: 5,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 9.5),
        ),
      ],
    );
  }
}

class _TodayHeroSliverDelegate extends SliverPersistentHeaderDelegate {
  _TodayHeroSliverDelegate({
    required this.minExtentHeight,
    required this.maxExtentHeight,
    required this.template,
    required this.heroAsset,
    required this.exerciseCount,
    required this.plannedSets,
    required this.completedSets,
    required this.totalSets,
    required this.ratio,
    required this.isCompleted,
    required this.isInProgress,
    required this.hasSession,
    required this.sessionStatus,
    required this.onAction,
  });

  final double minExtentHeight;
  final double maxExtentHeight;
  final WorkoutTemplate template;
  final String heroAsset;
  final int exerciseCount;
  final int plannedSets;
  final int completedSets;
  final int totalSets;
  final double ratio;
  final bool isCompleted;
  final bool isInProgress;
  final bool hasSession;
  final SessionStatus? sessionStatus;
  final VoidCallback onAction;

  @override
  double get minExtent => minExtentHeight;

  @override
  double get maxExtent => maxExtentHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final span = (maxExtent - minExtent).clamp(1.0, double.infinity);
    final t = (shrinkOffset / span).clamp(0.0, 1.0);
    final screenWidth = MediaQuery.of(context).size.width;
    final expandedOpacity = (1.0 - t * 1.8).clamp(0.0, 1.0);
    final collapsedOpacity = ((t - 0.35) / 0.65).clamp(0.0, 1.0);

    final buttonLabel = isCompleted
        ? 'View Details'
        : (isInProgress ? 'Continue Workout' : 'Start Workout');

    return SizedBox.expand(
      child: ClipRect(
        child: ColoredBox(
          color: AppColors.background,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Stack(
              children: [
                if (expandedOpacity > 0.01)
                  Opacity(
                    opacity: expandedOpacity,
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [Color(0xFF241406), Color(0xFF141414)],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: AppColors.primaryOrange.withValues(
                              alpha: 0.35,
                            ),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: lerpDouble(182, 118, t),
                              width: double.infinity,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Positioned(
                                    right: -12,
                                    top: 0,
                                    bottom: 0,
                                    width: screenWidth * 0.60,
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
                                          stops: [0.0, 0.34, 0.92, 1.0],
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
                                          errorBuilder: (_, __, ___) =>
                                              const SizedBox.shrink(),
                                        ),
                                      ),
                                    ),
                                  ),
                                  Padding(
                                    padding: EdgeInsets.only(
                                      right: screenWidth * 0.40,
                                      top: 2,
                                      bottom: 2,
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          template.name.toUpperCase(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.primaryText,
                                            fontSize: 30,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.7,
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
                                        const SizedBox(height: 6),
                                        Container(
                                          width: 32,
                                          height: 3,
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryOrange,
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 5,
                                          children: [
                                            _chip(
                                              Icons.fitness_center,
                                              '$exerciseCount Exercises',
                                            ),
                                            _chip(
                                              Icons.layers_outlined,
                                              hasSession
                                                  ? '$completedSets/$totalSets Sets'
                                                  : '$plannedSets Sets',
                                            ),
                                            _chip(
                                              Icons.schedule_outlined,
                                              template.estimatedDurationLabel,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            WorkoutProgressBar(
                              ratio: ratio,
                              isCompleted: isCompleted,
                              label: isCompleted
                                  ? (sessionStatus == SessionStatus.completed
                                        ? 'Workout Completed'
                                        : 'Partially Completed')
                                  : 'Workout Progress',
                            ),
                            const SizedBox(height: 10),
                            PrimaryBlueButton(
                              label: isCompleted
                                  ? 'View Session Details'
                                  : (isInProgress
                                        ? 'Continue Workout'
                                        : 'Start Workout'),
                              icon: isCompleted
                                  ? Icons.check_circle_outline
                                  : Icons.play_arrow_rounded,
                              height: 48,
                              onPressed: onAction,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (collapsedOpacity > 0.01)
                  Opacity(
                    opacity: collapsedOpacity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondaryBackground,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border, width: 0.8),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      template.name.toUpperCase(),
                                      style: const TextStyle(
                                        color: AppColors.primaryText,
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '$exerciseCount exercises · ${hasSession ? '$completedSets/$totalSets' : '$plannedSets'} sets',
                                      style: const TextStyle(
                                        color: AppColors.secondaryText,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(
                                height: 38,
                                child: FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primaryOrange,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: onAction,
                                  child: Text(
                                    buttonLabel,
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: ratio,
                              minHeight: 5,
                              backgroundColor: AppColors.cardBackground,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                isCompleted
                                    ? AppColors.success
                                    : AppColors.limeAccent,
                              ),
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
      ),
    );
  }

  Widget _chip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: AppColors.primaryOrange),
          const SizedBox(width: 4),
          Text(
            text,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TodayHeroSliverDelegate oldDelegate) {
    return template.id != oldDelegate.template.id ||
        completedSets != oldDelegate.completedSets ||
        totalSets != oldDelegate.totalSets ||
        isCompleted != oldDelegate.isCompleted ||
        isInProgress != oldDelegate.isInProgress ||
        maxExtentHeight != oldDelegate.maxExtentHeight;
  }
}

class _WeeklyCalendarSliverDelegate extends SliverPersistentHeaderDelegate {
  _WeeklyCalendarSliverDelegate({required this.child, required this.extent});

  final Widget child;
  final double extent;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant _WeeklyCalendarSliverDelegate oldDelegate) =>
      true;
}
