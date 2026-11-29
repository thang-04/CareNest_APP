import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_day_strip.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_timeline.dart';
import 'package:carenest_app/features/parent/my_child/data/fake_my_child_source.dart';
import 'package:carenest_app/features/parent/my_child/domain/my_child.dart';

/// Hoạt động của lớp bé theo ngày được chọn, từ giáo án ngày đã ban hành (EDU-37).
class ChildActivitiesScreen extends StatefulWidget {
  const ChildActivitiesScreen({
    super.key,
    required this.childId,
    this.initialDay,
    this.source = const FakeMyChildSource(),
  });

  final String childId;

  /// Ngày mở đầu; null ⇒ hôm nay theo BE.
  final DateTime? initialDay;
  final MyChildSource source;

  @override
  State<ChildActivitiesScreen> createState() => _ChildActivitiesScreenState();
}

class _ChildActivitiesScreenState extends State<ChildActivitiesScreen> {
  late DateTime? _date = widget.initialDay;
  late Future<ActivityDay> _day = _load();

  @override
  void didUpdateWidget(ChildActivitiesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.childId != widget.childId ||
        oldWidget.source != widget.source ||
        oldWidget.initialDay != widget.initialDay) {
      _date = widget.initialDay;
      _day = _load();
    }
  }

  Future<ActivityDay> _load() =>
      widget.source.loadActivities(widget.childId, date: _date);

  void _open(DateTime date) => setState(() {
    _date = date;
    _day = _load();
  });

  DateTime _offset(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  String? _activityDescription(ActivityGroup group) {
    final prefix = '${group.label.trim().toLowerCase()}:';
    final lines = group.items
        .map((item) => item.trim())
        .map(
          (item) => item.toLowerCase().startsWith(prefix)
              ? item.substring(prefix.length).trim()
              : item,
        )
        .where((item) => item.isNotEmpty)
        .toSet();
    return lines.isEmpty ? null : lines.join('\n');
  }

  String _weekLabel(DateTime monday) {
    final friday = _offset(monday, 4);
    final start = monday.month == friday.month
        ? '${monday.day}'
        : DateLabels.dayMonth(monday);
    return 'Hoạt động tuần · $start–${DateLabels.dayMonth(friday)}';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hoạt động dạy học')),
      body: FutureBuilder<ActivityDay>(
        future: _day,
        builder: (context, snapshot) {
          final day = snapshot.data;
          final selected = _date ?? day?.date;
          final monday = selected == null ? null : mondayOf(selected);
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            children: [
              if (monday != null) ...[
                AppCard(
                  dense: true,
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Tuần trước',
                        onPressed: () => _open(_offset(monday, -7)),
                        icon: const Icon(AppIcons.back),
                      ),
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(
                              AppIcons.review,
                              size: AppSizes.iconTile,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: AppSpacing.space2),
                            Expanded(
                              child: Text(
                                _weekLabel(monday),
                                style: textTheme.titleSmall,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tuần sau',
                        onPressed: () => _open(_offset(monday, 7)),
                        icon: const Icon(AppIcons.chevronRight),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.space3),
                AppDayStrip(
                  days: [for (var i = 0; i < 5; i++) _offset(monday, i)],
                  selected: selected!,
                  onChanged: _open,
                ),
                const SizedBox(height: AppSpacing.space4),
              ],
              if (snapshot.connectionState == ConnectionState.waiting)
                const AppSkeletonList(rows: 4)
              else if (snapshot.hasError)
                AppErrorState(
                  title: 'Chưa tải được dữ liệu trong ngày',
                  message: loadFailureMessage(snapshot.error),
                  onRetry: () => setState(() {
                    _day = _load();
                  }),
                )
              else if (day != null) ...[
                Semantics(
                  header: true,
                  child: Text(
                    'Hoạt động ngày ${DateLabels.dayMonth(day.date)}',
                    style: textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: AppSpacing.space3),
                if (day.groups.isEmpty)
                  const AppEmptyState(
                    icon: AppIcons.calendarOff,
                    title: 'Lớp chưa có giáo án ngày này',
                    message:
                        'Hoạt động hiện khi giáo án ngày của lớp đã được duyệt.',
                  )
                else
                  AppTimeline(
                    entries: [
                      for (final group in day.groups)
                        AppTimelineEntry(
                          title: group.label,
                          subtitle: _activityDescription(group),
                        ),
                    ],
                  ),
              ],
            ],
          );
        },
      ),
    );
  }
}
