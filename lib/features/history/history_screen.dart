import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_motion.dart';
import '../../core/widgets/premium_segmented_control.dart';
import '../../core/widgets/session_status_chip.dart';
import '../../data/models/enums.dart';
import '../../data/models/workout_session.dart';
import '../../data/repositories/analytics_repository.dart';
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
                              'Your workouts, streaks & past sessions',
                              style: TextStyle(
                                color: AppColors.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.secondaryBackground,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.primaryOrange.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        child: IconButton(
                          tooltip: 'Jump to Today',
                          padding: EdgeInsets.zero,
                          icon: const Icon(
                            Icons.calendar_month_outlined,
                            color: AppColors.primaryOrange,
                            size: 20,
                          ),
                          onPressed: () {
                            final now = DateTime.now();
                            setState(() {
                              _focusedMonth = DateTime(now.year, now.month);
                              _selectedDate = DateTime(
                                now.year,
                                now.month,
                                now.day,
                              );
                              _showCalendar = true;
                            });
                          },
                        ),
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
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1F1F1F), AppColors.secondaryBackground],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.primaryOrange.withValues(alpha: 0.42),
          width: 0.9,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            top: -28,
            right: -28,
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.primaryOrange.withValues(alpha: 0.24),
                    AppColors.primaryOrange.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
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
                  duration: AppMotion.effective(
                    context,
                    AppMotion.smallTransition,
                  ),
                  child: GridView.builder(
                    key: ValueKey(
                      '${_focusedMonth.year}_${_focusedMonth.month}',
                    ),
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: leadingBlanks + daysInMonth,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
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
                const Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _DotLegend(color: AppColors.push, label: 'Push'),
                    _DotLegend(color: AppColors.pull, label: 'Pull'),
                    _DotLegend(color: AppColors.legs, label: 'Legs'),
                    _DotLegend(color: AppColors.partialAmber, label: 'Partial'),
                    _DotLegend(color: AppColors.restGrey, label: 'Rest'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRecordsBelowCalendar(
    WorkoutSession? selectedSession,
    List<WorkoutSession> recentSessions,
  ) {
    return [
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
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: const Text('See All', style: TextStyle(fontSize: 12)),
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
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSessionsListView(List<WorkoutSession> sessions) {
    if (sessions.isEmpty) {
      return const Center(
        child: Text(
          'No workouts logged yet.\nStart today\'s workout from the Today tab.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.secondaryText, fontSize: 13),
        ),
      );
    }

    return ListView.separated(
      key: const PageStorageKey<String>('history_sessions_scroll'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: sessions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final s = sessions[index];
        return _WorkoutHistoryCard(
          session: s,
          isExpanded: _expandedSessionId == s.id,
          onToggleExpand: () {
            setState(() {
              _expandedSessionId = _expandedSessionId == s.id ? null : s.id;
            });
          },
        );
      },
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

  @override
  Widget build(BuildContext context) {
    final category = session.template?.category ?? WorkoutCategory.rest;
    final catColor = AppColors.forCategory(category);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border, width: 0.8),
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
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.fitness_center,
                      color: catColor,
                      size: 18,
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
                          '${session.workoutDate} • ${session.totalCompletedSets}/${session.totalPrescribedSets} sets • ${session.totalVolume.round()} kg',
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
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 1, color: AppColors.border),
                        const SizedBox(height: 8),
                        ...session.exercises.map(
                          (se) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    se.exercise?.name ?? '',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.secondaryText,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${se.completedSetsCount}/${se.prescribedSets} sets',
                                  style: const TextStyle(
                                    color: AppColors.primaryText,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => SessionDetailScreen(
                                    sessionId: session.id!,
                                  ),
                                ),
                              );
                            },
                            icon: const Icon(Icons.open_in_new, size: 14),
                            label: const Text(
                              'View / Edit Session',
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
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
