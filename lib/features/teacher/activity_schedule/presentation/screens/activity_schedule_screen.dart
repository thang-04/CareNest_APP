import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_day_strip.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/features/teacher/activity_schedule/data/fake_activity_schedule_source.dart';
import 'package:carenest_app/features/teacher/activity_schedule/domain/activity_schedule.dart';
import 'package:carenest_app/features/teacher/class_roster/data/fake_class_roster_source.dart';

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
  late final Future<WeekSchedule> _week = widget.source.loadWeek(
    widget.classId,
  );
  late DateTime _selected = widget.initialDay;

  Future<void> _openGoals(ScheduleEntry entry) => showAppBottomSheet<void>(
    context: context,
    title: entry.title,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entry.detail case final detail?) ...[
          Text(detail, style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: AppSpacing.space3),
        ],
        Text('Mục tiêu', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.space2),
        AppCard(
          flush: true,
          child: AppDividedColumn(
            children: [
              for (final (index, goal) in entry.goals.indexed)
                AppListRow(
                  title: goal.number == null
                      ? 'Mục tiêu ${index + 1}'
                      : 'Mục tiêu ${goal.number}',
                  subtitle: Text(goal.text),
                ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FutureBuilder<WeekSchedule>(
      future: _week,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Hoạt động dạy học')),
            body: const AppErrorState(
              title: 'Chưa tải được hoạt động',
              message: 'Kiểm tra kết nối mạng rồi thử lại.',
            ),
          );
        }
        final week = snapshot.data;
        final weekEnd = week?.weekStart.add(const Duration(days: 4));
        final selected = week == null
            ? _selected
            : _selected.isBefore(week.weekStart)
            ? week.weekStart
            : _selected.isAfter(weekEnd!)
            ? weekEnd
            : _selected;
        return Scaffold(
          appBar: AppBar(title: const Text('Hoạt động dạy học')),
          body: week == null
              ? const Padding(
                  padding: EdgeInsets.all(AppSpacing.pagePadding),
                  child: AppSkeletonList(rows: 5),
                )
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.pagePadding),
                  children: [
                    AppDayStrip(
                      days: [
                        for (var i = 0; i < 5; i++)
                          week.weekStart.add(Duration(days: i)),
                      ],
                      selected: selected,
                      onChanged: (value) => setState(() => _selected = value),
                    ),
                    const SizedBox(height: AppSpacing.space3),
                    AppCard(
                      dense: true,
                      child: Row(
                        children: [
                          const Icon(
                            AppIcons.review,
                            size: AppSizes.iconTile,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: AppSpacing.space3),
                          Expanded(
                            child: Text(
                              '${week.theme} · ${week.weekStart.day}–${DateLabels.dayMonth(weekEnd!)}',
                              style: textTheme.titleSmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.space4),
                    Semantics(
                      header: true,
                      child: Text(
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
                            for (final entry in entries)
                              AppListRow(
                                leading: const Icon(
                                  AppIcons.review,
                                  size: AppSizes.iconInline,
                                  color: AppColors.primary,
                                ),
                                title: entry.title,
                                subtitle: entry.detail == null
                                    ? null
                                    : Text(entry.detail!),
                                trailing: entry.goals.isEmpty
                                    ? null
                                    : AppStatusBadge(
                                        label: '${entry.goals.length} mục tiêu',
                                        tone: AppStatusTone.blue,
                                      ),
                                showChevron: entry.goals.isNotEmpty,
                                onTap: entry.goals.isEmpty
                                    ? null
                                    : () => _openGoals(entry),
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
                ),
        );
      },
    );
  }
}
