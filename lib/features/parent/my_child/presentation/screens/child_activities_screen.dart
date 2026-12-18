import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';

import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/activity_week_filter.dart';
import 'package:carenest_app/core/widgets/app_segmented.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/features/parent/my_child/data/fake_my_child_source.dart';
import 'package:carenest_app/features/parent/my_child/domain/my_child.dart';
import 'package:carenest_app/features/parent/my_child/domain/school_hours.dart';
import 'package:carenest_app/features/parent/my_child/presentation/widgets/school_hours_view.dart';

enum ActivitiesTab { classroom, school }

/// Lịch hoạt động: hoạt động của lớp bé theo ngày, từ giáo án ngày đã ban hành (EDU-37), và giờ chung
/// của trường (ATT-06; user chốt 19/12/2026 đặt thành tab, không thêm mục ở Trang chủ).
class ChildActivitiesScreen extends StatefulWidget {
  const ChildActivitiesScreen({
    super.key,
    required this.childId,
    this.initialDay,
    this.initialTab = ActivitiesTab.classroom,
    this.source = const FakeMyChildSource(),
    this.onRequestLeave,
  });

  final String childId;

  /// Ngày mở đầu; null ⇒ hôm nay theo BE.
  final DateTime? initialDay;

  /// Thông báo đổi giờ mở thẳng tab Giờ của trường.
  final ActivitiesTab initialTab;
  final MyChildSource source;

  /// Mở form xin nghỉ từ tab Giờ của trường; null ⇒ ẩn link.
  final VoidCallback? onRequestLeave;

  @override
  State<ChildActivitiesScreen> createState() => _ChildActivitiesScreenState();
}

class _ChildActivitiesScreenState extends State<ChildActivitiesScreen> {
  int? _expanded;
  late DateTime? _date = widget.initialDay;
  late ActivitiesTab _tab = widget.initialTab;

  // Chỉ tải khi mở tab tương ứng
  Future<ActivityDay>? _day;
  Future<SchoolHours>? _hours;

  @override
  void didUpdateWidget(ChildActivitiesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.childId != widget.childId ||
        oldWidget.source != widget.source ||
        oldWidget.initialDay != widget.initialDay) {
      _expanded = null;
      _date = widget.initialDay;
      _day = null;
    }
    if (oldWidget.source != widget.source) _hours = null;
    if (oldWidget.initialTab != widget.initialTab) _tab = widget.initialTab;
  }

  Future<ActivityDay> _load() =>
      widget.source.loadActivities(widget.childId, date: _date);

  void _open(DateTime date) => setState(() {
    _expanded = null;
    _date = date;
    _day = _load();
  });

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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch hoạt động')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pagePadding),
        children: [
          AppSegmented<ActivitiesTab>(
            segments: const [
              (ActivitiesTab.classroom, 'Hoạt động của lớp'),
              (ActivitiesTab.school, 'Giờ của trường'),
            ],
            selected: _tab,
            onChanged: (tab) => setState(() => _tab = tab),
          ),
          const SizedBox(height: AppSpacing.space4),
          switch (_tab) {
            ActivitiesTab.classroom => _buildClassActivities(textTheme),
            ActivitiesTab.school => _buildSchoolHours(),
          },
        ],
      ),
    );
  }

  Widget _buildSchoolHours() => FutureBuilder<SchoolHours>(
    future: _hours ??= widget.source.loadSchoolHours(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const AppSkeletonList(rows: 5);
      }
      final hours = snapshot.data;
      if (snapshot.hasError || hours == null) {
        return AppErrorState(
          title: 'Chưa tải được giờ của trường',
          message: loadFailureMessage(snapshot.error),
          onRetry: () => setState(() => _hours = null),
        );
      }
      return SchoolHoursView(
        hours: hours,
        onRequestLeave: widget.onRequestLeave,
      );
    },
  );

  Widget _buildClassActivities(
    TextTheme textTheme,
  ) => FutureBuilder<ActivityDay>(
    future: _day ??= _load(),
    builder: (context, snapshot) {
      final day = snapshot.data;
      final selected = _date ?? day?.date;
      final monday = selected == null ? null : mondayOf(selected);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (monday != null) ...[
            ActivityWeekFilter(selected: selected!, onChanged: _open),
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
              AppCard(
                flush: true,
                child: AppDividedColumn(
                  children: [
                    for (final (index, group) in day.groups.indexed)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AppListRow(
                            title: group.label,
                            trailing: Icon(
                              _expanded == index
                                  ? AppIcons.chevronUp
                                  : AppIcons.chevronDown,
                            ),
                            onTap: () => setState(
                              () =>
                                  _expanded = _expanded == index ? null : index,
                            ),
                          ),
                          if (_expanded == index)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.space4,
                                0,
                                AppSpacing.space4,
                                AppSpacing.space4,
                              ),
                              child: Text(
                                _activityDescription(group) ??
                                    'Chưa có chi tiết.',
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
          ],
        ],
      );
    },
  );
}
