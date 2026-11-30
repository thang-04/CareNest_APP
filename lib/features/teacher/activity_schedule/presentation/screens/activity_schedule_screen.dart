import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/activity_week_filter.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/teacher/activity_schedule/data/fake_activity_schedule_source.dart';
import 'package:carenest_app/features/teacher/activity_schedule/data/live_activity_schedule_source.dart';
import 'package:carenest_app/features/teacher/activity_schedule/domain/activity_schedule.dart';
import 'package:carenest_app/features/teacher/class_roster/data/fake_class_roster_source.dart';
import 'package:carenest_app/features/teacher/school_year/presentation/selected_school_year.dart';

/// Lịch hoạt động — mockup T10, CHỈ XEM; bỏ phần duyệt/ký giáo án (OBS-08, plan K3).
class ActivityScheduleScreen extends StatefulWidget {
  const ActivityScheduleScreen({
    super.key,
    required this.initialDay,
    this.classId = FakeClassRosterSource.classId,
    this.source = const FakeActivityScheduleSource(),
  });

  final DateTime initialDay;
  final String classId;
  final ActivityScheduleSource source;

  @override
  State<ActivityScheduleScreen> createState() => _ActivityScheduleScreenState();
}

class _ActivityScheduleScreenState extends State<ActivityScheduleScreen> {
  static DateTime _schoolDay(DateTime day) =>
      mondayOf(day).add(Duration(days: day.weekday.clamp(1, 5) - 1));

  late DateTime _selected = _schoolDay(widget.initialDay);
  late final String? _yearId = SelectedSchoolYear.apiYearId;
  bool _initialized = false;

  Future<WeekSchedule> _loadInitial() async {
    final yearId = _yearId;
    if (widget.source case final LiveActivityScheduleSource source
        when yearId != null) {
      final last = await source.lastReadableDate(widget.classId, yearId);
      if (last != null) _selected = _schoolDay(last);
    }
    _initialized = true;
    return _load();
  }

  Future<WeekSchedule> _load() =>
      widget.source.loadWeek(widget.classId, weekOf: mondayOf(_selected));
  late Future<WeekSchedule> _week = _loadInitial();
  void _open(DateTime day) => setState(() {
    final changed = mondayOf(day) != mondayOf(_selected);
    _selected = day;
    _expandedEntryKey = null;
    if (changed) _week = _load();
  });
  String? _expandedEntryKey;

  void _toggleEntry(DateTime day, int index) {
    final key = '${day.toIso8601String()}-$index';
    setState(() => _expandedEntryKey = _expandedEntryKey == key ? null : key);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<WeekSchedule>(
      future: _week,
      builder: (context, snapshot) {
        final week = snapshot.data;
        final selected = _selected;
        return Scaffold(
          appBar: AppBar(title: const Text('Hoạt động dạy học')),
          body: ListView(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            children: [
              if (_initialized)
                ActivityWeekFilter(
                  selected: selected,
                  onChanged: _open,
                  label: week?.theme ?? 'Hoạt động tuần',
                ),
              const SizedBox(height: AppSpacing.space4),
              if (snapshot.connectionState == ConnectionState.waiting)
                const AppSkeletonList(rows: 5)
              else if (snapshot.hasError)
                AppErrorState(
                  title: 'Chưa tải được hoạt động',
                  message: loadFailureMessage(snapshot.error),
                  onRetry: () => setState(() {
                    _week = _initialized ? _load() : _loadInitial();
                  }),
                )
              else if (week != null) ...[
                Semantics(
                  header: true,
                  child: Text(
                    _yearId == null &&
                            DateUtils.isSameDay(selected, widget.initialDay)
                        ? 'Hoạt động dạy học hôm nay'
                        : 'Hoạt động ngày ${DateLabels.dayMonth(selected)}',
                    style: textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: AppSpacing.space3),
                if (week.days[selected.weekday] case final entries?)
                  AppCard(
                    flush: true,
                    child: AppDividedColumn(
                      children: [
                        for (final (index, entry) in entries.indexed)
                          _ActivityEntry(
                            entry: entry,
                            expanded:
                                _expandedEntryKey ==
                                '${selected.toIso8601String()}-$index',
                            onTap: () => _toggleEntry(selected, index),
                          ),
                      ],
                    ),
                  )
                else
                  const AppEmptyState(
                    title: 'Chưa có lịch',
                    message: 'Ngày này chưa có hoạt động.',
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ActivityEntry extends StatelessWidget {
  const _ActivityEntry({
    required this.entry,
    required this.expanded,
    required this.onTap,
  });

  final ScheduleEntry entry;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppListRow(
          title: entry.title,
          titleMaxLines: 3,
          trailing: AnimatedRotation(
            turns: expanded ? 0.5 : 0,
            duration: const Duration(milliseconds: 180),
            child: const Icon(
              AppIcons.chevronDown,
              size: AppSizes.iconInline,
              color: AppColors.textMuted,
            ),
          ),
          onTap: onTap,
        ),
        if (expanded)
          Container(
            key: ValueKey('activity-detail-${entry.title}'),
            margin: const EdgeInsets.fromLTRB(
              AppSpacing.space4,
              0,
              AppSpacing.space4,
              AppSpacing.space4,
            ),
            padding: const EdgeInsets.all(AppSpacing.space4),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entry.detail case final detail?) ...[
                  Text('Chi tiết', style: textTheme.labelLarge),
                  const SizedBox(height: AppSpacing.space1),
                  Text(detail, style: textTheme.bodyMedium),
                ],
                if (entry.detail != null && entry.goals.isNotEmpty)
                  const SizedBox(height: AppSpacing.space4),
                if (entry.goals.isNotEmpty) ...[
                  Text(
                    'Mục tiêu (${entry.goals.length})',
                    style: textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.space2),
                  for (final (index, goal) in entry.goals.indexed) ...[
                    if (index > 0) const SizedBox(height: AppSpacing.space3),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${index + 1}.', style: textTheme.bodyMedium),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                goal.number == null
                                    ? 'Mục tiêu ${index + 1}'
                                    : 'Mục tiêu ${goal.number}',
                                style: textTheme.titleSmall,
                              ),
                              Text(goal.text, style: textTheme.bodyMedium),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          ),
      ],
    );
  }
}
