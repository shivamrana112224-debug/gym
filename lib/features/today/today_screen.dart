import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

            final exAsync = ref.watch(templateExercisesProvider(template.id));
            final templateExercises = exAsync.valueOrNull ?? [];
            final plannedSets = templateExercises.fold<int>(
              0,
              (sum, e) => sum + e.prescribedSets,
            );
            final completedSets = matchingSession?.totalCompletedSets ?? 0;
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
            final nutritionAsync = ref.watch(dailyNutritionSummaryProvider);
            final visibleCount = math.min(2, templateExercises.length);

            return RefreshIndicator(
              color: AppColors.primaryOrange,
              onRefresh: () async {
                ref.read(workoutDataVersionProvider.notifier).state++;
                ref.read(nutritionDataVersionProvider.notifier).state++;
                ref.read(bodyDataVersionProvider.notifier).state++;
              },
              child: CustomScrollView(
                key: const PageStorageKey<String>('today_scroll'),
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 12, 8),
                    sliver: SliverToBoxAdapter(
                      child: _buildHeader(
                        context,
                        now,
                        selectedDate,
                        selectedWeekday,
                      ),
                    ),
                  ),
                  if (activeSession != null &&
                      activeSession.id != matchingSession?.id)
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: _buildResumeBanner(context, activeSession),
                      ),
                    ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    sliver: SliverToBoxAdapter(
                      child: _buildQuickSummaryRow(
                        context,
                        ref,
                        nutritionAsync.valueOrNull,
                      ),
                    ),
                  ),
                  if (!template.isRestDay) ...[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      sliver: SliverToBoxAdapter(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                              onTap: () => _showAllExercisesSheet(
                                context: context,
                                template: template,
                                exercises: templateExercises,
                                matchingSession: matchingSession,
                                selectedDateYmd: selectedDateYmd,
                                plannedSets: plannedSets,
                                isCompleted: isCompleted,
                                isInProgress: isInProgress,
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
                        itemCount: visibleCount,
                        itemBuilder: (context, i) => _buildExerciseTile(
                          context: context,
                          index: i,
                          item: templateExercises[i],
                          template: template,
                          matchingSession: matchingSession,
                          selectedDateYmd: selectedDateYmd,
                          animate: !_hasPlayedEntrance,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildExerciseTile({
    required BuildContext context,
    required int index,
    required WorkoutTemplateExercise item,
    required WorkoutTemplate template,
    required WorkoutSession? matchingSession,
    required String selectedDateYmd,
    required bool animate,
  }) {
    final ex = item.exercise;
    final se = matchingSession?.exercises
        .where((e) => e.exerciseId == item.exerciseId)
        .firstOrNull;
    final doneCount = se?.completedSetsCount ?? 0;
    final isDone = se?.isExerciseCompleted ?? false;

    return StaggeredFadeSlide(
      index: index,
      animate: animate,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: InkWell(
          onTap: () async {
            final repo = ref.read(workoutRepositoryProvider);
            final active = await repo.startOrResumeSession(
              templateId: template.id,
              workoutDate: selectedDateYmd,
            );
            ref.read(workoutDataVersionProvider.notifier).state++;
            if (!context.mounted) return;
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ExerciseLoggingScreen(
                  sessionId: active.id!,
                  initialExerciseIndex: index,
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            constraints: const BoxConstraints(minHeight: 66),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDone
                    ? AppColors.success.withValues(alpha: 0.45)
                    : AppColors.border,
                width: 0.75,
              ),
            ),
            child: Row(
              children: [
                Hero(
                  tag: 'exercise_hero_${ex?.id ?? index}',
                  child: ExerciseThumbnail(
                    assetPath: ex?.assetPath ?? '',
                    size: 48,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        ex?.name ?? '',
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Wrap(
                        spacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${item.prescribedSets} sets × ${item.repRangeLabel}',
                            style: const TextStyle(
                              color: AppColors.secondaryText,
                              fontSize: 12,
                            ),
                          ),
                          if (item.dropSetEligible) CategoryBadge.dropSet(),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDone
                        ? AppColors.success.withValues(alpha: 0.16)
                        : AppColors.inputBackground,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isDone
                          ? AppColors.success.withValues(alpha: 0.45)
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
                                ? AppColors.limeAccent
                                : AppColors.primaryText),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  isDone ? Icons.check_circle : Icons.chevron_right,
                  size: 20,
                  color: isDone ? AppColors.success : AppColors.secondaryText,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good Morning,';
    if (hour < 17) return 'Good Afternoon,';
    return 'Good Evening,';
  }

  Future<void> _editUserName(BuildContext context, String currentName) async {
    final ctrl = TextEditingController(text: currentName);
    final saved = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: const Text('Your Name'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            hintText: 'Enter your name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved != null && saved.isNotEmpty) {
      await ref.read(databaseHelperProvider).setSetting('user_name', saved);
      ref.read(bodyDataVersionProvider.notifier).state++;
    }
  }

  Widget _buildHeader(
    BuildContext context,
    DateTime now,
    DateTime selectedDate,
    int selectedWeekday,
  ) {
    final isToday = selectedWeekday == now.weekday;
    final userName = ref.watch(userNameProvider).valueOrNull ?? 'Shivam';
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
              InkWell(
                onTap: () => _editUserName(context, userName),
                borderRadius: BorderRadius.circular(8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                          height: 1.1,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: AppColors.mutedText,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 3),
              Text(
                isToday
                    ? 'Stay consistent. Build stronger.'
                    : DateFormat('EEEE · MMM d, yyyy').format(selectedDate),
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
                'This Week — PPL (6 Days)',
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

  Widget _buildQuickSummaryRow(
    BuildContext context,
    WidgetRef ref,
    DailyNutritionSummary? summary,
  ) {
    final calConsumed = (summary?.totalCalories ?? 0).round();
    final calTarget = (summary?.goal.caloriesTarget ?? 2400).round();
    final waterMl = summary?.totalWaterMl ?? 0;
    final waterTarget = summary?.goal.waterMlTarget ?? 3000;

    final weightLogs = ref.watch(bodyWeightLogsProvider).valueOrNull ?? [];
    final settings =
        ref.watch(bodySettingsProvider).valueOrNull ?? const <String, String>{};
    final weightUnit = (settings['body_weight_unit'] == 'lbs') ? 'lbs' : 'kg';
    final latestWeightKg = weightLogs.isNotEmpty
        ? weightLogs.first.weightKg
        : null;
    final weightText = latestWeightKg == null
        ? '-- $weightUnit'
        : '${(weightUnit == 'lbs' ? latestWeightKg * 2.20462262 : latestWeightKg).toStringAsFixed(1)} $weightUnit';

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _QuickActionSummaryCard(
              icon: Icons.restaurant_rounded,
              accent: AppColors.primaryOrange,
              title: 'Nutrition',
              value: '${NumberFormat('#,###').format(calConsumed)} kcal',
              subtitle: '/ ${NumberFormat('#,###').format(calTarget)} kcal',
              actionLabel: '+ Log intake',
              onTap: () => _showNutritionSheet(context, summary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionSummaryCard(
              icon: Icons.water_drop_rounded,
              accent: AppColors.water,
              title: 'Water',
              value: '${NumberFormat('#,###').format(waterMl)} ml',
              subtitle: '/ ${NumberFormat('#,###').format(waterTarget)} ml',
              actionLabel: '+ Add water',
              onTap: () => _showWaterSheet(context, summary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickActionSummaryCard(
              icon: Icons.accessibility_new_rounded,
              accent: AppColors.secondaryOrange,
              title: 'Body',
              value: weightText,
              subtitle: 'Latest weight',
              actionLabel: '+ Log weight',
              onTap: () => showLogBodyWeightSheet(
                context: context,
                ref: ref,
                weightLogs: weightLogs,
                preferredWeightUnit: weightUnit,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showNutritionSheet(
    BuildContext context,
    DailyNutritionSummary? summary,
  ) async {
    final todayYmd = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final proCtrl = TextEditingController(
      text: (summary?.totalProtein ?? 0) > 0
          ? summary!.totalProtein.toStringAsFixed(0)
          : '',
    );
    final carbCtrl = TextEditingController(
      text: (summary?.totalCarbs ?? 0) > 0
          ? summary!.totalCarbs.toStringAsFixed(0)
          : '',
    );
    final fatCtrl = TextEditingController(
      text: (summary?.totalFats ?? 0) > 0
          ? summary!.totalFats.toStringAsFixed(0)
          : '',
    );
    final targetKcal = (summary?.goal.caloriesTarget ?? 2400).round();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.62,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (ctx, scrollController) => StatefulBuilder(
          builder: (ctx, setModalState) {
            final p = double.tryParse(proCtrl.text.trim()) ?? 0;
            final c = double.tryParse(carbCtrl.text.trim()) ?? 0;
            final f = double.tryParse(fatCtrl.text.trim()) ?? 0;
            final totalKcal = ((p * 4) + (c * 4) + (f * 9)).round();

            return Container(
              decoration: const BoxDecoration(
                color: AppColors.cardBackground,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: ListView(
                controller: scrollController,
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
                  const SizedBox(height: 12),
                  const Text(
                    'Log Nutrition',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Update your total daily intake',
                        style: TextStyle(
                          color: AppColors.secondaryText,
                          fontSize: 12.5,
                        ),
                      ),
                      Text(
                        '${NumberFormat('#,###').format(totalKcal)} kcal',
                        style: const TextStyle(
                          color: AppColors.primaryOrange,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'Daily target: ${NumberFormat('#,###').format(targetKcal)} kcal',
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: proCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      labelText:
                          'Protein (g) · Target ${(summary?.goal.proteinTarget ?? 125).round()} g',
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: carbCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      labelText:
                          'Carbs (g) · Target ${(summary?.goal.carbsTarget ?? 318).round()} g',
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: fatCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setModalState(() {}),
                    decoration: InputDecoration(
                      labelText:
                          'Fats (g) · Target ${(summary?.goal.fatsTarget ?? 70).round()} g',
                      hintText: '0',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: () async {
                        final pv = (double.tryParse(proCtrl.text.trim()) ?? 0)
                            .clamp(0.0, 1000.0);
                        final cv = (double.tryParse(carbCtrl.text.trim()) ?? 0)
                            .clamp(0.0, 2000.0);
                        final fv = (double.tryParse(fatCtrl.text.trim()) ?? 0)
                            .clamp(0.0, 1000.0);
                        await ref
                            .read(nutritionRepositoryProvider)
                            .saveManualDailyMacros(
                              date: todayYmd,
                              protein: pv,
                              carbs: cv,
                              fats: fv,
                            );
                        ref.read(nutritionDataVersionProvider.notifier).state++;
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: const Text('Save Nutrition'),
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

  Future<void> _showWaterSheet(
    BuildContext context,
    DailyNutritionSummary? summary,
  ) async {
    final todayYmd = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final customCtrl = TextEditingController(text: '250');
    final currentMl = summary?.totalWaterMl ?? 0;
    final targetMl = summary?.goal.waterMlTarget ?? 3000;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.48,
        minChildSize: 0.35,
        maxChildSize: 0.85,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: ListView(
            controller: scrollController,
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
              const SizedBox(height: 12),
              const Text(
                'Add Water',
                style: TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Today: ${NumberFormat('#,###').format(currentMl)} / ${NumberFormat('#,###').format(targetMl)} ml',
                style: const TextStyle(
                  color: AppColors.water,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [250, 500, 1000]
                    .map(
                      (ml) => Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: ml == 1000 ? 0 : 8),
                          child: OutlinedButton(
                            onPressed: () async {
                              await ref
                                  .read(nutritionRepositoryProvider)
                                  .addWater(todayYmd, ml);
                              ref
                                  .read(nutritionDataVersionProvider.notifier)
                                  .state++;
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                            child: Text('+$ml ml'),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: customCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Custom amount (ml)',
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: () async {
                    final ml = int.tryParse(customCtrl.text.trim()) ?? 0;
                    if (ml <= 0) return;
                    await ref
                        .read(nutritionRepositoryProvider)
                        .addWater(todayYmd, ml);
                    ref.read(nutritionDataVersionProvider.notifier).state++;
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Save Water'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAllExercisesSheet({
    required BuildContext context,
    required WorkoutTemplate template,
    required List<WorkoutTemplateExercise> exercises,
    required WorkoutSession? matchingSession,
    required String selectedDateYmd,
    required int plannedSets,
    required bool isCompleted,
    required bool isInProgress,
  }) async {
    final ctaLabel = isCompleted
        ? 'View Session Details'
        : (isInProgress ? 'Continue Workout' : 'Start Workout');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (ctx, scrollController) => Container(
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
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
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Today's Exercises",
                          style: TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${template.name} · ${exercises.length} exercises · $plannedSets sets',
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
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: exercises.length,
                  itemBuilder: (context, i) => _buildExerciseTile(
                    context: context,
                    index: i,
                    item: exercises[i],
                    template: template,
                    matchingSession: matchingSession,
                    selectedDateYmd: selectedDateYmd,
                    animate: false,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              PrimaryBlueButton(
                label: ctaLabel,
                icon: isCompleted
                    ? Icons.check_circle_outline
                    : Icons.play_arrow_rounded,
                height: 48,
                onPressed: () {
                  Navigator.pop(ctx);
                  _openSession(
                    context,
                    template,
                    selectedDateYmd,
                    matchingSession,
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActionSummaryCard extends StatelessWidget {
  const _QuickActionSummaryCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.actionLabel,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String value;
  final String subtitle;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border, width: 0.8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(icon, size: 15, color: accent),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryText,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.mutedText,
                fontSize: 10.5,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              actionLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
