import 'package:flutter/material.dart';

import 'package:carenest_app/core/utils/class_labels.dart';
import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/layouts/app_bottom_dock.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_month_calendar.dart';
import 'package:carenest_app/core/widgets/app_segmented.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/core/widgets/app_text_field.dart';
import 'package:carenest_app/features/parent/leave_notice/data/fake_leave_notice_source.dart';
import 'package:carenest_app/features/parent/leave_notice/domain/leave_notice.dart';
import 'package:carenest_app/features/parent/leave_notice/presentation/leave_notice_status.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';

/// Xin nghỉ cho bé — bố cục Figma PH03 (chốt 17/11), style Clay của DESIGN.md:
/// ô Từ ngày / Đến ngày mở lịch tháng trong sheet, lịch có dấu ngày đã báo nghỉ.
/// Ngày qua cut-off hay đã chốt suất do BE từ chối (ATT-05b); form chỉ hỗ trợ nhập.
class LeaveNoticeFormScreen extends StatefulWidget {
  const LeaveNoticeFormScreen({
    super.key,
    required this.child,
    required this.onOpenSent,
    required this.onSubmitted,
    this.source,
  });

  final ChildSummary child;
  final VoidCallback onOpenSent;
  final VoidCallback onSubmitted;
  final LeaveNoticeSource? source;

  static const reasonMaxLength = 500;

  @override
  State<LeaveNoticeFormScreen> createState() => _LeaveNoticeFormScreenState();
}

class _LeaveNoticeFormScreenState extends State<LeaveNoticeFormScreen> {
  late final LeaveNoticeSource _source =
      widget.source ?? FakeLeaveNoticeSource.shared;
  // Gợi ý ngày làm việc kế tiếp (bỏ thứ Bảy, Chủ nhật) để form không báo lỗi ngay khi mở; BE vẫn kiểm ngày học
  late DateTime _from = _nextWeekday(_source.today);
  late DateTime _to = _from;

  /// Ngày đã có đơn nghỉ (để không báo trùng); tải lỗi ⇒ để trống, không chặn form.
  Set<DateTime> _reportedDays = const {};
  LeaveSession _session = LeaveSession.fullDay;

  LeaveMealPlan? _mealPlan;
  Object? _previewError;
  bool _previewLoading = false;
  int _previewRequest = 0;
  Future<LeaveAttendanceSchedule?>? _attendanceSchedule;

  /// Công tắc "Bé tham gia ăn" cho bữa của buổi còn học; BE mặc định có ăn.
  bool _eats = true;
  final _reason = TextEditingController();
  String? _reasonError;
  String? _submitError;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _loadReported();
    _loadPreview();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadReported() async {
    try {
      final notices = await _source.loadNotices(widget.child.id);
      final days = <DateTime>{};
      for (final notice in notices) {
        if (notice.status == LeaveNoticeStatus.cancelled) continue;
        days.addAll(
          notice.schoolDays.where(
            (day) =>
                !day.isAfter(notice.lastDay) &&
                (notice.noticeOnly || !notice.skippedDates.contains(day)),
          ),
        );
      }
      if (mounted) setState(() => _reportedDays = days);
    } catch (_) {
      // Thiếu dấu ngày đã báo vẫn gửi được đơn; BE kiểm tra trùng
    }
  }

  static DateTime _nextWeekday(DateTime today) {
    var day = today.add(const Duration(days: 1));
    while (day.weekday >= DateTime.saturday) {
      day = day.add(const Duration(days: 1));
    }
    return day;
  }

  DateTime get _lastDay => _source.today.add(const Duration(days: 180));

  bool get _isHalfDay => _session != LeaveSession.fullDay;

  bool get _singleToday => _from == _to && _from == _source.today;

  static const _afterCutoff = 4017;
  static const _noSchoolDay = 4021;
  static const _afternoonStarted = 4032;
  static const _alreadyAbsent = 4033;

  Set<LeaveSession> get _locked {
    if (!_singleToday) return const {};
    if (_mealPlan?.noticeOnly == true) {
      return const {LeaveSession.fullDay, LeaveSession.morning};
    }
    if (_previewError case ApiFailure(
      errorCode: _noSchoolDay || _afternoonStarted || _alreadyAbsent,
    )) {
      return LeaveSession.values.toSet();
    }
    return const {};
  }

  bool get _previewRejected => switch (_previewError) {
    ApiFailure(:final status) => status >= 400 && status < 500,
    _ => false,
  };

  Future<void> _loadPreview() async {
    final request = ++_previewRequest;
    final from = _from;
    final to = _to;
    final singleToday = _singleToday;
    var session = _session;
    setState(() {
      _mealPlan = null;
      _previewError = null;
      _previewLoading = true;
      _submitError = null;
    });
    try {
      LeaveMealPlan plan;
      try {
        plan = await _source.loadMealPlan(widget.child.id, from, to, session);
      } on ApiFailure catch (error) {
        if (!singleToday ||
            error.errorCode != _afterCutoff ||
            session == LeaveSession.afternoon) {
          rethrow;
        }
        if (!mounted || request != _previewRequest) return;
        session = LeaveSession.afternoon;
        plan = await _source.loadMealPlan(widget.child.id, from, to, session);
      }
      if (!mounted || request != _previewRequest) return;
      setState(() {
        if (session != _session) _eats = true;
        _session = session;
        _mealPlan = plan;
        _previewLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _previewRequest) return;
      setState(() {
        _previewError = error;
        _previewLoading = false;
      });
    }
  }

  void _selectSession(LeaveSession session) {
    setState(() {
      _session = session;
      _eats = true;
    });
    _loadPreview();
  }

  Future<LeaveAttendanceSchedule?>? _loadTodaySchedule() {
    if (_from != _source.today) return null;
    return _source
        .loadAttendanceSchedule(_from)
        .then<LeaveAttendanceSchedule?>(
          (schedule) => schedule,
          onError: (_) => null,
        );
  }

  void _retryPreview() {
    setState(() {
      _attendanceSchedule = _loadTodaySchedule();
    });
    _loadPreview();
  }

  Future<void> _pickFrom() async {
    final day = await _pickDay(
      title: 'Chọn ngày bắt đầu nghỉ',
      initial: _from,
      firstDay: _source.today,
    );
    if (day == null || !mounted) return;
    setState(() {
      _from = day;
      if (_to.isBefore(day)) _to = day;
      _attendanceSchedule = _loadTodaySchedule();
    });
    _loadPreview();
  }

  Future<void> _pickTo() async {
    final day = await _pickDay(
      title: 'Chọn ngày kết thúc nghỉ',
      initial: _to,
      firstDay: _from,
    );
    if (day == null || !mounted) return;
    setState(() => _to = day);
    _loadPreview();
  }

  Future<DateTime?> _pickDay({
    required String title,
    required DateTime initial,
    required DateTime firstDay,
  }) {
    return showAppBottomSheet<DateTime>(
      context: context,
      title: title,
      builder: (sheetContext) => _LeaveDayPicker(
        initial: initial,
        firstDay: firstDay,
        lastDay: _lastDay,
        reportedDays: _reportedDays,
        onPicked: (day) => Navigator.of(sheetContext).pop(day),
      ),
    );
  }

  Widget _dateFields(BuildContext context) {
    final from = AppDateField(
      label: 'Từ ngày',
      labelSuffix: '*',
      value: DateLabels.date(_from),
      onTap: _submitting ? null : _pickFrom,
    );
    final to = AppDateField(
      label: 'Đến ngày',
      labelSuffix: '*',
      value: DateLabels.date(_to),
      onTap: _submitting ? null : _pickTo,
    );
    // Chữ hệ thống lớn: hai ô cạnh nhau phải ngắt ngày giữa chừng ⇒ xếp dọc
    if (MediaQuery.textScalerOf(context).scale(1) > 1.2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          from,
          const SizedBox(height: AppSpacing.space4),
          to,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: from),
        const SizedBox(width: AppSpacing.space3),
        Expanded(child: to),
      ],
    );
  }

  Future<void> _submit() async {
    if (_submitting || _submitted || _previewLoading || _previewRejected) {
      return;
    }
    final reason = _reason.text.trim();
    setState(() {
      _reasonError = reason.isEmpty ? 'Nhập lý do nghỉ.' : null;
      _submitError = null;
    });
    if (_reasonError != null) return;
    setState(() => _submitting = true);
    final LeaveNotice notice;
    try {
      notice = await _source.submit(
        LeaveNoticeDraft(
          childId: widget.child.id,
          from: _from,
          to: _to,
          session: _session,
          reason: reason,
          eats: _sentEats,
        ),
      );
    } catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          // BE từ chối (trùng ngày, qua giờ chốt, quá dài…) ⇒ câu BE; còn lại coi như lỗi mạng
          _submitError = error is ApiFailure && error.status < 500
              ? error.message
              : 'Chưa gửi được đơn. Kiểm tra mạng rồi gửi lại.';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _submitting = false;
      _submitted = true;
    });
    // Luôn xác nhận đã gửi: không có bước này phụ huynh phải tự dò đơn trong danh sách
    final skipped = !notice.noticeOnly && notice.skippedDates.isNotEmpty
        ? notice.skippedDates.map(DateLabels.dayMonth).join(', ')
        : null;
    await showAppBottomSheet<void>(
      context: context,
      title: 'Đã gửi đơn',
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            skipped != null
                ? 'Giữ nguyên điểm danh ngày $skipped vì đã qua giờ chốt.'
                : _teacherNotice,
          ),
          const SizedBox(height: AppSpacing.space4),
          AppButton(
            label: 'Xem đơn đã gửi',
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      ),
    );
    if (!mounted) return;
    widget.onSubmitted();
  }

  String get _teacherNotice {
    if (_from != _to) {
      return 'Giáo viên phụ trách bé vào các ngày nghỉ sẽ nhận được thông báo.';
    }
    return widget.child.homeroomTeacher == null
        ? 'Giáo viên ${classLabel(widget.child.className, lower: true)} sẽ nhận được thông báo về đơn này.'
        : '${widget.child.homeroomTeacher} (GV ${classLabel(widget.child.className, lower: true)}) sẽ nhận được thông báo về đơn này.';
  }

  /// `eats` gửi BE: chỉ đơn nửa buổi; buổi còn học không có bữa ⇒ null (BE bỏ qua).
  bool? get _sentEats {
    final plan = _mealPlan;
    return _isHalfDay &&
            plan != null &&
            !plan.noticeOnly &&
            plan.keptMeals.isNotEmpty
        ? _eats
        : null;
  }

  /// Dòng đậm đầu hộp (Figma PH03): bữa nào huỷ theo đơn, lấy từ cách chia bữa BE trả.
  String? get _mealNotice {
    final plan = _mealPlan;
    if (plan == null) return null;
    if (plan.noticeOnly) {
      return 'Đã qua giờ chốt: chỉ báo nghỉ được buổi chiều. '
          'Đơn chỉ báo cô giáo. Suất ăn hôm nay giữ nguyên.';
    }
    final days = _from == _to
        ? 'ngày ${DateLabels.dayMonth(_from)}'
        : 'các ngày áp dụng từ ${DateLabels.dayMonth(_from)} đến ${DateLabels.dayMonth(_to)}';
    if (!_isHalfDay) {
      return plan.offMeals.isEmpty
          ? 'Suất ăn $days không đổi.'
          : 'Suất ăn $days sẽ được huỷ tự động.';
    }
    final mealDay = _from != _to && plan.appliedDates.isNotEmpty
        ? 'ngày ${DateLabels.dayMonth(plan.appliedDates.first)} (ngày áp dụng đầu tiên)'
        : days;
    final cancelled = [...plan.offMeals, if (!_eats) ...plan.keptMeals];
    if (cancelled.isEmpty) return 'Suất ăn $mealDay không đổi.';
    final kept = _eats && plan.keptMeals.isNotEmpty
        ? ', bé vẫn ăn bữa ${plan.keptMeals.labels} ở trường'
        : '';
    return 'Suất ${cancelled.labels} $mealDay sẽ được huỷ tự động$kept.';
  }

  /// Lựa chọn ăn của đơn nửa buổi (ATT-12): một công tắc cho các bữa của buổi còn học.
  List<Widget> _mealChoice(TextTheme textTheme) {
    if (!_isHalfDay) return const [];
    final plan = _mealPlan;
    final muted = textTheme.bodyMedium?.copyWith(color: AppColors.textMuted);
    if (plan == null || plan.noticeOnly) return const [];
    if (plan.keptMeals.isEmpty) {
      return [
        const SizedBox(height: AppSpacing.space4),
        Text('Buổi còn học không có bữa ăn của nhóm tuổi bé.', style: muted),
      ];
    }
    return [
      const SizedBox(height: AppSpacing.space4),
      Text(
        'Bé có ăn bữa ${plan.keptMeals.labels} ở trường không?',
        style: textTheme.labelLarge,
      ),
      const SizedBox(height: AppSpacing.space2),
      AppSegmented<bool>(
        segments: const [(true, 'Có ăn'), (false, 'Không ăn')],
        selected: _eats,
        onChanged: _submitting
            ? (_) {}
            : (value) => setState(() => _eats = value),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final plan = _mealPlan;
    final previewError = _previewError;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xin nghỉ cho bé'),
        actions: [
          AppLinkButton(
            label: 'Đơn đã gửi',
            onPressed: _submitting || _submitted ? null : widget.onOpenSent,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pagePadding),
        children: [
          AppCard(
            dense: true,
            child: Row(
              children: [
                AppAvatar(
                  childId: widget.child.id,
                  name: widget.child.fullName,
                ),
                const SizedBox(width: AppSpacing.space3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Bé ${widget.child.fullName}',
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        classLabel(widget.child.className),
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.space4),
          _dateFields(context),
          const SizedBox(height: AppSpacing.space4),
          Text('Buổi nghỉ', style: textTheme.labelLarge),
          const SizedBox(height: AppSpacing.space2),
          AppSegmented<LeaveSession>(
            segments: [
              for (final session in LeaveSession.values)
                (session, session.label),
            ],
            selected: _session,
            disabled: _locked,
            onChanged: _submitting ? (_) {} : _selectSession,
          ),
          if (_attendanceSchedule case final schedule?)
            FutureBuilder<LeaveAttendanceSchedule?>(
              future: schedule,
              builder: (context, snapshot) {
                final hours = snapshot.data;
                if (snapshot.connectionState != ConnectionState.done ||
                    hours == null) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.space2),
                  child: Text(
                    'Giờ chốt ${hours.attendanceCutoff} · '
                    'Buổi chiều bắt đầu ${hours.afternoonStart}',
                    style: textTheme.bodyMedium,
                  ),
                );
              },
            ),
          if (previewError != null) ...[
            const SizedBox(height: AppSpacing.space2),
            AppBanner(
              kind: AppBannerKind.danger,
              message: previewError is ApiFailure && _previewRejected
                  ? previewError.message
                  : 'Chưa tải được thông tin xem trước.',
            ),
            if (!_previewRejected)
              Align(
                alignment: Alignment.centerLeft,
                child: AppLinkButton(
                  label: 'Thử lại',
                  onPressed: _submitting ? null : _retryPreview,
                ),
              ),
          ],
          if (plan != null && !plan.noticeOnly && _from != _to) ...[
            const SizedBox(height: AppSpacing.space2),
            if (plan.appliedDates.isNotEmpty)
              Text(
                'Ngày áp dụng: ${plan.appliedDates.map(DateLabels.dayMonth).join(', ')}',
              ),
            if (plan.skippedDates.isNotEmpty)
              Text(
                'Đã qua giờ chốt: ${plan.skippedDates.map(DateLabels.dayMonth).join(', ')}',
              ),
          ],
          ..._mealChoice(textTheme),
          const SizedBox(height: AppSpacing.space4),
          AppTextField(
            label: 'Lý do',
            labelSuffix: '*',
            hint: 'Ví dụ: gia đình đưa bé đi khám răng',
            controller: _reason,
            multiline: true,
            enabled: !_submitting,
            errorText: _reasonError,
            helperText:
                '${_reason.text.length}/${LeaveNoticeFormScreen.reasonMaxLength} ký tự',
            maxLength: LeaveNoticeFormScreen.reasonMaxLength,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.space4),
          AppBanner(
            kind: AppBannerKind.warning,
            title: _mealNotice,
            message: _teacherNotice,
          ),
          if (_submitError != null) ...[
            const SizedBox(height: AppSpacing.space3),
            AppBanner(kind: AppBannerKind.danger, message: _submitError!),
          ],
        ],
      ),
      bottomNavigationBar: AppBottomDock(
        children: [
          AppButton(
            label: 'Gửi đơn xin nghỉ',
            loadingLabel: 'Đang gửi',
            isLoading: _submitting,
            expand: true,
            onPressed: _submitted || _previewLoading || _previewRejected
                ? null
                : _submit,
          ),
        ],
      ),
    );
  }
}

/// Lịch tháng trong sheet của ô Từ ngày / Đến ngày: chạm một ngày là chọn và đóng sheet.
/// Ngày ngoài `firstDay`…`lastDay` không chọn được; ngày đã báo nghỉ có chấm và chữ.
class _LeaveDayPicker extends StatefulWidget {
  const _LeaveDayPicker({
    required this.initial,
    required this.firstDay,
    required this.lastDay,
    required this.reportedDays,
    required this.onPicked,
  });

  final DateTime initial;
  final DateTime firstDay;
  final DateTime lastDay;
  final Set<DateTime> reportedDays;
  final ValueChanged<DateTime> onPicked;

  @override
  State<_LeaveDayPicker> createState() => _LeaveDayPickerState();
}

class _LeaveDayPickerState extends State<_LeaveDayPicker> {
  late DateTime _month = DateTime(widget.initial.year, widget.initial.month);

  bool _isSelectable(DateTime day) =>
      !day.isBefore(widget.firstDay) && !day.isAfter(widget.lastDay);

  void _shiftMonth(int delta) =>
      setState(() => _month = DateTime(_month.year, _month.month + delta));

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Tháng trước',
              onPressed:
                  _month.isAfter(
                    DateTime(widget.firstDay.year, widget.firstDay.month),
                  )
                  ? () => _shiftMonth(-1)
                  : null,
              icon: const Icon(AppIcons.back),
            ),
            Expanded(
              child: Text(
                'Tháng ${_month.month}, ${_month.year}',
                textAlign: TextAlign.center,
                style: textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: 'Tháng sau',
              onPressed:
                  _month.isBefore(
                    DateTime(widget.lastDay.year, widget.lastDay.month),
                  )
                  ? () => _shiftMonth(1)
                  : null,
              icon: const Icon(AppIcons.chevronRight),
            ),
          ],
        ),
        AppMonthCalendar(
          month: _month,
          selected: widget.initial,
          isDayEnabled: _isSelectable,
          markers: {
            for (final day in widget.reportedDays)
              if (day.year == _month.year && day.month == _month.month)
                day.day: const AppDayMarker(
                  tone: AppStatusTone.approval,
                  label: 'Đã báo nghỉ',
                ),
          },
          onSelected: widget.onPicked,
        ),
        if (widget.reportedDays.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.space2),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: AppStatusColors.of(
                    context,
                  ).tone(AppStatusTone.approval).main,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.space2),
              Expanded(
                child: Text(
                  'Ngày đã báo nghỉ',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
