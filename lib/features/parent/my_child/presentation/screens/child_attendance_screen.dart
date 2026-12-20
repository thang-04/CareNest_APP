import 'package:flutter/material.dart';

import 'package:carenest_app/features/parent/school_year/domain/child_school_year.dart';
import 'package:carenest_app/features/parent/school_year/presentation/parent_selected_year.dart';
import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_month_calendar.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_stat_tile.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/features/parent/my_child/data/fake_my_child_source.dart';
import 'package:carenest_app/features/parent/my_child/domain/my_child.dart';
import 'package:carenest_app/features/parent/my_child/presentation/widgets/my_child_widgets.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';

extension on AttendanceDayStatus {
  String get label => switch (this) {
    AttendanceDayStatus.present => 'Có mặt',
    AttendanceDayStatus.excused => 'Nghỉ có phép',
    AttendanceDayStatus.absent => 'Vắng',
    AttendanceDayStatus.notRecorded => 'Chưa điểm danh',
  };

  AppStatusTone get tone => switch (this) {
    AttendanceDayStatus.present => AppStatusTone.green,
    AttendanceDayStatus.excused => AppStatusTone.blue,
    AttendanceDayStatus.absent => AppStatusTone.red,
    AttendanceDayStatus.notRecorded => AppStatusTone.gray,
  };
}

/// Số ngày BE trả, nửa buổi 0,5 (ATT-14): "8" hoặc "8,5".
String _count(double value) => value == value.roundToDouble()
    ? '${value.toInt()}'
    : '$value'.replaceAll('.', ',');

/// Điểm danh & bữa ăn theo tháng — mockup P10. Số đếm là BE trả (ATT-01, ATT-04).
class ChildAttendanceScreen extends StatefulWidget {
  const ChildAttendanceScreen({
    super.key,
    required this.childId,
    this.year,
    required this.initialDay,
    this.source = const FakeMyChildSource(),
  });

  final String childId;
  final DateTime initialDay;
  final MyChildSource source;

  /// Năm học đang chọn (ô Năm học); null ⇒ tháng hiện tại như trước (Xem thử).
  final ChildSchoolYear? year;

  @override
  State<ChildAttendanceScreen> createState() => _ChildAttendanceScreenState();
}

class _ChildAttendanceScreenState extends State<ChildAttendanceScreen> {
  late final DateTime _today = DateUtils.dateOnly(widget.initialDay);
  late DateTime _shown = _monthOf(
    widget.year?.monthRange(_today)?.to ?? _today,
  );
  late Future<AttendanceMonth> _month = _load();
  late DateTime? _selected = _defaultDay();

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  // Lỗi hiện qua FutureBuilder; ignore() để lỗi tới trước lần dựng kế tiếp không thành lỗi không ai bắt
  Future<AttendanceMonth> _load() => widget.source.loadAttendance(
    widget.childId,
    year: widget.year,
    month: _shown,
  )..ignore();

  /// Tháng hiện tại chọn sẵn hôm nay; tháng khác để phụ huynh tự chọn ngày.
  DateTime? _defaultDay() =>
      DateUtils.isSameMonth(_shown, _today) ? _today : null;

  /// Tháng liền trước / sau còn trong năm học đang chọn và không quá hôm nay (ATT-15); null ⇒ khóa nút.
  VoidCallback? _shift(int delta) {
    final target = DateUtils.addMonthsToMonthDate(_shown, delta);
    if (widget.year?.monthRange(_today, month: target) == null) return null;
    return () => setState(() {
      _shown = target;
      _selected = _defaultDay();
      _month = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Điểm danh & bữa ăn')),
      // Ô năm và nút tháng luôn hiện, kể cả khi tháng đang tải hoặc lỗi
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pagePadding),
        children: [
          const ParentYearChip(),
          const SizedBox(height: AppSpacing.space3),
          AppCard(
            dense: true,
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Tháng trước',
                  icon: const Icon(AppIcons.back),
                  onPressed: _shift(-1),
                ),
                Expanded(
                  child: Text(
                    DateLabels.month(_shown),
                    textAlign: TextAlign.center,
                    style: textTheme.titleSmall,
                  ),
                ),
                IconButton(
                  tooltip: 'Tháng sau',
                  icon: const Icon(AppIcons.chevronRight),
                  onPressed: _shift(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.space3),
          FutureBuilder<AttendanceMonth>(
            key: ValueKey(_shown),
            future: _month,
            builder: _monthBody,
          ),
        ],
      ),
    );
  }

  Widget _monthBody(
    BuildContext context,
    AsyncSnapshot<AttendanceMonth> snapshot,
  ) {
    if (snapshot.connectionState != ConnectionState.done) {
      return const AppSkeletonList(rows: 3);
    }
    final month = snapshot.data;
    if (month == null) {
      return AppErrorState(
        title: 'Chưa tải được điểm danh',
        message: loadFailureMessage(snapshot.error),
        onRetry: () => setState(() => _month = _load()),
      );
    }
    final textTheme = Theme.of(context).textTheme;
    final selected = _selected;
    final selectedDay = month.days
        .where((day) => DateUtils.isSameDay(day.date, selected))
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppStatRow(
          tiles: [
            AppStatTile(
              value: _count(month.presentCount),
              label: 'Có mặt',
              tone: AppStatusTone.green,
            ),
            AppStatTile(
              value: _count(month.excusedCount),
              label: 'Có phép',
              tone: AppStatusTone.blue,
            ),
            AppStatTile(
              value: _count(month.absentCount),
              label: 'Vắng',
              tone: AppStatusTone.red,
            ),
            if (month.cancelledMealCount case final cancelled?)
              AppStatTile(
                value: '$cancelled',
                label: 'Suất huỷ',
                tone: AppStatusTone.gray,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),
        AppCard(
          dense: true,
          child: Column(
            children: [
              AppMonthCalendar(
                month: month.month,
                selected: _selected,
                markers: {
                  for (final day in month.days)
                    day.date.day: AppDayMarker(
                      tone: day.status.tone,
                      label: day.status.label,
                    ),
                },
                onSelected: (date) => setState(() => _selected = date),
              ),
              const SizedBox(height: AppSpacing.space3),
              const _Legend(),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space3),
        AppCard(
          dense: true,
          child: selectedDay == null
              ? Text(
                  selected == null
                      ? 'Chọn một ngày để xem chi tiết.'
                      : '${DateLabels.weekdayDate(selected)}: chưa có dữ liệu điểm danh.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                )
              : _DayDetail(day: selectedDay),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final status = AppStatusColors.of(context);
    final textStyle = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: AppColors.textSecondary);
    Widget item(Color color, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: AppSpacing.space1),
        Flexible(child: Text(label, style: textStyle)),
      ],
    );
    return ExcludeSemantics(
      child: Wrap(
        spacing: AppSpacing.space3,
        runSpacing: AppSpacing.space1,
        children: [
          item(status.tone(AppStatusTone.green).main, 'Có mặt'),
          item(status.tone(AppStatusTone.blue).main, 'Nghỉ có phép'),
          item(status.tone(AppStatusTone.red).main, 'Vắng'),
          item(AppColors.textDisabled, 'Cuối tuần'),
        ],
      ),
    );
  }
}

class _DayDetail extends StatelessWidget {
  const _DayDetail({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.space2,
          runSpacing: AppSpacing.space2,
          children: [
            Text(DateLabels.weekdayDate(day.date), style: textTheme.titleSmall),
            AppStatusBadge(label: day.status.label, tone: day.status.tone),
          ],
        ),
        const SizedBox(height: AppSpacing.space2),
        if (day.absentPart case final part?)
          InfoLine(
            // Nửa buổi theo đơn hoặc đón sớm trước mốc đủ ngày (PCK-04); BE không phân biệt
            label: 'Nghỉ nửa ngày',
            value: part == AbsentPart.morning ? 'Buổi sáng' : 'Buổi chiều',
          ),
        if (day.arrivedAt case final arrived?)
          InfoLine(label: 'Đến lớp', value: DateLabels.time24(arrived)),
        if (day.healthLine case final health?)
          InfoLine(label: 'Đầu ngày', value: health),
        if (day.healthNote case final note?)
          InfoLine(label: 'Cô ghi', value: note),
        if (day.mealsLine case final meals?)
          InfoLine(label: 'Bữa', value: meals),
        if (day.pickupLine case final pickup?)
          InfoLine(label: 'Đón về', value: pickup),
        if (day.mealCancelled)
          const InfoLine(label: 'Suất ăn', value: 'Đã huỷ theo đơn xin nghỉ'),
      ],
    );
  }
}
