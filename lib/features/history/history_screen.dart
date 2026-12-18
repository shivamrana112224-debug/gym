import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/exercise_thumbnail.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../core/widgets/session_status_chip.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/analytics_repository.dart';
import '../settings/settings_screen.dart';
import 'session_detail_screen.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  bool _showCalendar = true;
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  int? _expandedSessionId;
  String _sessionsFilter = 'all_time';

  int _computeStreakDays(List<WorkoutSession> genuineSessions) {
    if (genuineSessions.isEmpty) return 0;
    final loggedDates = genuineSessions.map((s) => s.workoutDate).toSet();
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    // If today isn't logged yet, allow streak starting from yesterday.
    if (!loggedDates.contains(AnalyticsRepository.formatYmd(cursor)) &&
        cursor.weekday != DateTime.sunday) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    int streak = 0;
    for (int i = 0; i < 365; i++) {
      final ymd = AnalyticsRepository.formatYmd(cursor);
      if (loggedDates.contains(ymd)) {
        streak++;
      } else if (cursor.weekday == DateTime.sunday) {
        // Sunday is scheduled rest; don't break streak if skipped.
      } else {
        break;
      }
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  List<WorkoutSession> _applySessionsFilter(List<WorkoutSession> sessions) {
    final now = DateTime.now();
    switch (_sessionsFilter) {
      case 'last_4_weeks':
        final cutoff = AnalyticsRepository.formatYmd(
          now.subtract(const Duration(days: 28)),
        );
        return sessions
            .where((s) => s.workoutDate.compareTo(cutoff) >= 0)
            .toList();
      case 'this_month':
        final prefix = DateFormat('yyyy-MM').format(now);
        return sessions.where((s) => s.workoutDate.startsWith(prefix)).toList();
      case 'completed':
        return sessions
            .where((s) => s.status == SessionStatus.completed)
            .toList();
      case 'in_progress':
        return sessions
            .where(
              (s) =>
                  s.status == SessionStatus.inProgress ||
                  s.status == SessionStatus.partial,
            )
            .toList();
      default:
        return sessions;
    }
  }

  List<WorkoutSession> _genuineHistorySessions(
    List<WorkoutSession> allSessions,
    String todayYmd,
  ) {
    final genuine = allSessions.where((s) {
      if (s.workoutDate.compareTo(todayYmd) > 0) return false;
      return s.totalCompletedSets > 0 ||
          s.totalCompletedDropSets > 0 ||
          s.status == SessionStatus.completed ||
          s.status == SessionStatus.partial;
    }).toList();
    genuine.sort((a, b) {
      final cmp = b.workoutDate.compareTo(a.workoutDate);
      if (cmp != 0) return cmp;
      return (b.id ?? 0).compareTo(a.id ?? 0);
    });
    return genuine;
  }

  @override
  Widget build(BuildContext context) {
    final sessionsAsync = ref.watch(allSessionsProvider);
    final todayYmd = AnalyticsRepository.formatYmd(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Fixed header — never scrolls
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
                              'History',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Track your workouts, streaks & past sessions',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _historyHeaderIcon(
                        tooltip: 'Progress Analytics',
                        icon: Icons.bar_chart_rounded,
                        iconColor: AppColors.primaryOrange,
                        onTap: () {
                          ref.read(bottomTabIndexProvider.notifier).state = 3;
                        },
                      ),
                      const SizedBox(width: 8),
                      _historyHeaderIcon(
                        tooltip: 'Settings',
                        icon: Icons.settings_outlined,
                        iconColor: AppColors.primaryText,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SettingsScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  PremiumSegmentedControl<bool>(
                    selectedValue: _showCalendar,
                    options: const [
                      SegmentOption(
                        value: true,
                        label: 'Calendar',
                        icon: Icons.calendar_today_outlined,
                      ),
                      SegmentOption(
                        value: false,
                        label: 'Sessions',
                        icon: Icons.format_list_bulleted_rounded,
                      ),
                    ],
                    onChanged: (val) => setState(() => _showCalendar = val),
                  ),
                ],
              ),
            ),
            Expanded(
              child: sessionsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Error: $e')),
                data: (allSessions) {
                  final genuine = _genuineHistorySessions(
                    allSessions,
                    todayYmd,
                  );
                  return AnimatedSwitcher(
                    duration: AppMotion.effective(
                      context,
                      AppMotion.smallTransition,
                    ),
                    child: _showCalendar
                        ? KeyedSubtree(
                            key: const ValueKey('calendar'),
                            child: _buildCalendarView(
                              context,
                              allSessions,
                              genuine,
                            ),
                          )
                        : KeyedSubtree(
                            key: const ValueKey('sessions'),
                            child: _buildSessionsListView(genuine),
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

  Widget _historyHeaderIcon({
    required String tooltip,
    required IconData icon,
    required Color iconColor,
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
          child: Icon(icon, color: iconColor, size: 20),
        ),
      ),
    );
  }

  Widget _buildCalendarCard(Map<String, WorkoutSession> byDate) {
    final firstOfMonth = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth = DateTime(
      _focusedMonth.year,
      _focusedMonth.month + 1,
      0,
    ).day;
    final leadingBlanks = firstOfMonth.weekday - 1;
    final selectedYmd = AnalyticsRepository.formatYmd(_selectedDate);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month - 1,
                      );
                    });
                  },
                  icon: const Icon(Icons.chevron_left, size: 20),
                ),
                Text(
                  DateFormat('MMMM yyyy').format(_focusedMonth),
                  style: const TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      _focusedMonth = DateTime(
                        _focusedMonth.year,
                        _focusedMonth.month + 1,
                      );
                    });
                  },
                  icon: const Icon(Icons.chevron_right, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _WeekdayHeader('Mon'),
                _WeekdayHeader('Tue'),
                _WeekdayHeader('Wed'),
                _WeekdayHeader('Thu'),
                _WeekdayHeader('Fri'),
                _WeekdayHeader('Sat'),
                _WeekdayHeader('Sun'),
              ],
            ),
            const SizedBox(height: 4),
            AnimatedSwitcher(
              duration: AppMotion.effective(context, AppMotion.smallTransition),
              child: GridView.builder(
                key: ValueKey('${_focusedMonth.year}_${_focusedMonth.month}'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: leadingBlanks + daysInMonth,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 4,
                  childAspectRatio: 1.2,
                ),
                itemBuilder: (context, idx) {
                  if (idx < leadingBlanks) return const SizedBox.shrink();
                  final day = idx - leadingBlanks + 1;
                  final date = DateTime(
                    _focusedMonth.year,
                    _focusedMonth.month,
                    day,
                  );
                  final ymd = AnalyticsRepository.formatYmd(date);
                  final s = byDate[ymd];
                  final isSelected = ymd == selectedYmd;

                  Color? dotColor;
                  if (s != null) {
                    if (s.status == SessionStatus.partial ||
                        s.status == SessionStatus.inProgress) {
                      dotColor = AppColors.partialAmber;
                    } else {
                      dotColor = AppColors.forCategory(
                        s.template?.category ?? WorkoutCategory.rest,
                      );
                    }
                  } else if (date.weekday == DateTime.sunday) {
                    dotColor = AppColors.restGrey;
                  }

                  return GestureDetector(
                    onTap: () => setState(() => _selectedDate = date),
                    child: AnimatedContainer(
                      duration: AppMotion.effective(
                        context,
                        AppMotion.smallTransition,
                      ),
                      curve: AppMotion.easeOut,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primaryOrange
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$day',
                            style: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : (s != null
                                        ? AppColors.primaryText
                                        : AppColors.secondaryText),
                              fontSize: 12,
                              fontWeight: isSelected || s != null
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.white.withValues(alpha: 0.9)
                                  : (dotColor ?? Colors.transparent),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 14,
                runSpacing: 4,
                children: [
                  _DotLegend(color: AppColors.push, label: 'Push'),
                  _DotLegend(color: AppColors.pull, label: 'Pull'),
                  _DotLegend(color: AppColors.legs, label: 'Legs'),
                  _DotLegend(color: AppColors.partialAmber, label: 'Partial'),
                  _DotLegend(color: AppColors.restGrey, label: 'Rest'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildRecordsBelowCalendar(
    WorkoutSession? selectedSession,
    List<WorkoutSession> recentSessions,
    int streakDays,
    int totalWorkouts,
    int totalSetsCompleted,
  ) {
    return [
      _HistoryUnifiedStatsCard(
        streakDays: streakDays,
        totalWorkouts: totalWorkouts,
        totalSetsCompleted: totalSetsCompleted,
      ),
      const SizedBox(height: 14),
      Text(
        DateFormat('EEE, MMM d, yyyy').format(_selectedDate),
        style: const TextStyle(
          color: AppColors.primaryText,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 8),
      if (selectedSession == null)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          decoration: BoxDecoration(
            color: AppColors.secondaryBackground,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border, width: 0.85),
          ),
          child: Column(
            children: [
              Icon(
                _selectedDate.weekday == DateTime.sunday
                    ? Icons.bedtime_outlined
                    : Icons.fitness_center_rounded,
                size: 30,
                color: AppColors.primaryOrange,
              ),
              const SizedBox(height: 10),
              Text(
                _selectedDate.weekday == DateTime.sunday
                    ? 'Scheduled Rest / Light Walking'
                    : 'No workout logged on this date.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.primaryText,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _selectedDate.weekday == DateTime.sunday
                    ? 'Prioritize recovery, sleep & light movement.'
                    : 'This day is currently empty.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.secondaryText,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        )
      else
        _WorkoutHistoryCard(
          session: selectedSession,
          isExpanded: _expandedSessionId == selectedSession.id,
          onToggleExpand: () {
            setState(() {
              _expandedSessionId = _expandedSessionId == selectedSession.id
                  ? null
                  : selectedSession.id;
            });
          },
        ),
      if (recentSessions.isNotEmpty) ...[
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Recent Sessions',
              style: TextStyle(
                color: AppColors.primaryText,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _showCalendar = false),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.primaryOrange,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('See All', style: TextStyle(fontSize: 12.5)),
                  SizedBox(width: 3),
                  Icon(Icons.arrow_forward_rounded, size: 13),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ...recentSessions.map(
          (s) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _WorkoutHistoryCard(
              session: s,
              isExpanded: _expandedSessionId == s.id,
              onToggleExpand: () {
                setState(() {
                  _expandedSessionId = _expandedSessionId == s.id ? null : s.id;
                });
              },
            ),
          ),
        ),
      ],
    ];
  }

  Widget _buildCalendarView(
    BuildContext context,
    List<WorkoutSession> allSessions,
    List<WorkoutSession> genuineSessions,
  ) {
    final byDate = <String, WorkoutSession>{};
    for (final s in allSessions) {
      if (s.totalCompletedSets > 0 ||
          s.totalCompletedDropSets > 0 ||
          s.status == SessionStatus.completed ||
          s.status == SessionStatus.partial) {
        byDate.putIfAbsent(s.workoutDate, () => s);
      }
    }

    final selectedYmd = AnalyticsRepository.formatYmd(_selectedDate);
    final selectedSession = byDate[selectedYmd];
    final recentSessions = genuineSessions.take(5).toList();
    final streakDays = _computeStreakDays(genuineSessions);
    final totalWorkouts = genuineSessions.length;
    final totalSetsCompleted = genuineSessions.fold<int>(
      0,
      (sum, s) => sum + s.totalCompletedSets,
    );
    final screenHeight = MediaQuery.of(context).size.height;

    // On larger screens keep the calendar pinned and scroll records below;
    // on smaller screens allow the calendar to scroll smoothly while header stays fixed.
    if (screenHeight >= 760) {
      return Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
            child: _buildCalendarCard(byDate),
          ),
          Expanded(
            child: ListView(
              key: const PageStorageKey<String>('history_records_scroll'),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
              children: _buildRecordsBelowCalendar(
                selectedSession,
                recentSessions,
                streakDays,
                totalWorkouts,
                totalSetsCompleted,
              ),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      key: const PageStorageKey<String>('history_calendar_scroll'),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
          sliver: SliverToBoxAdapter(child: _buildCalendarCard(byDate)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
          sliver: SliverList.list(
            children: _buildRecordsBelowCalendar(
              selectedSession,
              recentSessions,
              streakDays,
              totalWorkouts,
              totalSetsCompleted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSessionsListView(List<WorkoutSession> sessions) {
    final filtered = _applySessionsFilter(sessions);
    final totalCount = filtered.length;
    final completedCount = filtered
        .where((s) => s.status == SessionStatus.completed)
        .length;
    final completionPct = totalCount > 0
        ? ((completedCount / totalCount) * 100).round()
        : 0;

    return ListView.builder(
      key: const PageStorageKey<String>('history_sessions_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: filtered.isEmpty ? 2 : filtered.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _SessionsSummaryStat(
                      icon: Icons.fitness_center_rounded,
                      value: '$totalCount',
                      label: 'Total Sessions',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SessionsSummaryStat(
                      icon: Icons.emoji_events_rounded,
                      value: '$completedCount',
                      label: 'Completed',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SessionsSummaryStat(
                      icon: Icons.trending_up_rounded,
                      value: '$completionPct%',
                      label: 'Completion',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'All Sessions',
                    style: TextStyle(
                      color: AppColors.primaryText,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBackground,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border, width: 0.8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sessionsFilter,
                        isDense: true,
                        dropdownColor: AppColors.cardBackground,
                        style: const TextStyle(
                          color: AppColors.primaryText,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        icon: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: AppColors.secondaryText,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'all_time',
                            child: Text('All Time'),
                          ),
                          DropdownMenuItem(
                            value: 'last_4_weeks',
                            child: Text('Last 4 Weeks'),
                          ),
                          DropdownMenuItem(
                            value: 'this_month',
                            child: Text('This Month'),
                          ),
                          DropdownMenuItem(
                            value: 'completed',
                            child: Text('Completed'),
                          ),
                          DropdownMenuItem(
                            value: 'in_progress',
                            child: Text('In Progress'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _sessionsFilter = v);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
          );
        }

        if (filtered.isEmpty) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border, width: 0.8),
            ),
            child: const Column(
              children: [
                Icon(
                  Icons.fitness_center_rounded,
                  size: 32,
                  color: AppColors.mutedText,
                ),
                SizedBox(height: 10),
                Text(
                  'No workouts found',
                  style: TextStyle(
                    color: AppColors.primaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Start today\'s workout from the Today tab or change the filter above.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        }

        final s = filtered[index - 1];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _WorkoutHistoryCard(
            session: s,
            isExpanded: _expandedSessionId == s.id,
            onToggleExpand: () {
              setState(() {
                _expandedSessionId = _expandedSessionId == s.id ? null : s.id;
              });
            },
          ),
        );
      },
    );
  }
}

class _HistoryUnifiedStatsCard extends StatelessWidget {
  const _HistoryUnifiedStatsCard({
    required this.streakDays,
    required this.totalWorkouts,
    required this.totalSetsCompleted,
  });

  final int streakDays;
  final int totalWorkouts;
  final int totalSetsCompleted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            Expanded(
              child: _StatCol(
                icon: Icons.local_fire_department_rounded,
                iconColor: AppColors.primaryOrange,
                value: '$streakDays',
                label: 'Day Streak',
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 0.8,
              color: AppColors.border,
            ),
            Expanded(
              child: _StatCol(
                icon: Icons.event_available_rounded,
                iconColor: AppColors.success,
                value: '$totalWorkouts',
                label: 'Workouts',
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 0.8,
              color: AppColors.border,
            ),
            Expanded(
              child: _StatCol(
                icon: Icons.layers_rounded,
                iconColor: AppColors.primaryOrange,
                value: '$totalSetsCompleted',
                label: 'Sets Completed',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCol extends StatelessWidget {
  const _StatCol({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: iconColor),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.primaryText,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.secondaryText,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SessionsSummaryStat extends StatelessWidget {
  const _SessionsSummaryStat({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
      ),
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.primaryOrange.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: AppColors.primaryOrange),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryText,
              fontSize: 19,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _WorkoutHistoryCard extends StatelessWidget {
  const _WorkoutHistoryCard({
    required this.session,
    required this.isExpanded,
    required this.onToggleExpand,
  });

  final WorkoutSession session;
  final bool isExpanded;
  final VoidCallback onToggleExpand;

  String _anatomyForSession(WorkoutSession s) {
    final weekday = s.template?.weekday;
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
        final cat = s.template?.category ?? WorkoutCategory.rest;
        switch (cat) {
          case WorkoutCategory.push:
            return 'assets/muscles/push_chest.png';
          case WorkoutCategory.pull:
            return 'assets/muscles/pull_lats.png';
          case WorkoutCategory.legs:
            return 'assets/muscles/legs_quads.png';
          case WorkoutCategory.rest:
            return 'assets/muscles/rest_recovery.png';
        }
    }
  }

  void _showNotesDialog(BuildContext context) {
    final notes = session.notes?.trim() ?? '';
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text('${session.template?.name ?? 'Workout'} Notes'),
        content: Text(
          notes.isEmpty ? 'No notes recorded for this session.' : notes,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isExpanded
              ? AppColors.primaryOrange.withValues(alpha: 0.65)
              : AppColors.border,
          width: isExpanded ? 1.1 : 0.8,
        ),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: 56,
                      height: 40,
                      color: AppColors.background,
                      child: Image.asset(
                        _anatomyForSession(session),
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.template?.name ?? 'Workout',
                          style: const TextStyle(
                            color: AppColors.primaryText,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          () {
                            final volStr = NumberFormat(
                              '#,###',
                            ).format(session.totalVolume.round());
                            return '${session.totalCompletedSets}/${session.totalPrescribedSets} sets · $volStr kg';
                          }(),
                          style: const TextStyle(
                            color: AppColors.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SessionStatusChip.fromSession(
                    status: session.status,
                    completedSets: session.totalCompletedSets,
                    completedDropSets: session.totalCompletedDropSets,
                  ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: isExpanded ? 0.5 : 0.0,
                    duration: AppMotion.effective(
                      context,
                      AppMotion.smallTransition,
                    ),
                    child: const Icon(
                      Icons.expand_more,
                      color: AppColors.secondaryText,
                      size: 18,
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
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 10),
                        ...session.exercises.map(
                          (se) => Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              children: [
                                ExerciseThumbnail(
                                  assetPath: se.exercise?.assetPath ?? '',
                                  customPath: se.exercise?.customImagePath,
                                  size: 32,
                                  borderRadius: 7,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    se.exercise?.name ?? '',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.primaryText,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                if (se.isExerciseCompleted) ...[
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 14,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  '${se.completedSetsCount}/${se.prescribedSets} sets',
                                  style: const TextStyle(
                                    color: AppColors.secondaryText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: OutlinedButton.icon(
                                  onPressed: () => _showNotesDialog(context),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.primaryText,
                                    side: const BorderSide(
                                      color: AppColors.border,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.description_outlined,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    'View Notes',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: SizedBox(
                                height: 40,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => SessionDetailScreen(
                                          sessionId: session.id!,
                                        ),
                                      ),
                                    );
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.primaryOrange,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.edit_note_rounded,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'View / Edit Session',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _WeekdayHeader extends StatelessWidget {
  const _WeekdayHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.secondaryText,
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _DotLegend extends StatelessWidget {
  const _DotLegend({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(color: AppColors.secondaryText, fontSize: 11),
        ),
      ],
    );
  }
}
