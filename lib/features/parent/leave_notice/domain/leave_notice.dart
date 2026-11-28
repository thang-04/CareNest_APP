import 'package:flutter/foundation.dart';

/// BE dùng `ACTIVE` cho đơn đã gửi và `CANCELLED` khi huỷ toàn bộ (ATT-05).
enum LeaveNoticeStatus { submitted, cancelled }

/// Buổi nghỉ áp dụng cho các ngày học trong khoảng chọn (ATT-12).
enum LeaveSession { fullDay, morning, afternoon }

/// Bữa ăn — BE `MealSession` (MORNING / LUNCH / AFTERNOON).
enum LeaveMeal { morningSnack, lunch, afternoonSnack }

@immutable
class LeaveAttendanceSchedule {
  const LeaveAttendanceSchedule({
    required this.attendanceCutoff,
    required this.afternoonStart,
  });

  final String attendanceCutoff;
  final String afternoonStart;
}

/// Bữa theo lớp ngày áp dụng đầu tiên và các ngày áp dụng/bỏ qua do BE trả.
@immutable
class LeaveMealPlan {
  const LeaveMealPlan({
    required this.offMeals,
    required this.keptMeals,
    this.appliedDates = const [],
    this.skippedDates = const [],
    this.noticeOnly = false,
  });

  final List<LeaveMeal> offMeals;
  final List<LeaveMeal> keptMeals;
  final List<DateTime> appliedDates;
  final List<DateTime> skippedDates;

  /// Báo nghỉ chiều sau giờ chốt, giữ nguyên suất ăn (ATT-05b).
  final bool noticeOnly;
}

@immutable
class LeaveNotice {
  const LeaveNotice({
    required this.id,
    required this.childId,
    required this.from,
    required this.to,
    required this.session,
    required this.reason,
    required this.status,
    this.seenByTeacher = false,
    this.eats,
    this.eatsMeals = const [],
    this.noticeOnly = false,
    this.effectiveTo,
    this.skippedDates = const [],
    this.schoolDays = const [],
  });

  final String id;
  final String childId;
  final DateTime from;
  final DateTime to;
  final LeaveSession session;
  final String reason;
  final LeaveNoticeStatus status;

  /// Giáo viên đã xem/ghi nhận (ATT-05: GV chỉ xem, không duyệt) — BE trả.
  final bool seenByTeacher;

  /// BE `eats`: null = không áp dụng (cả ngày, hoặc buổi còn học không có bữa).
  final bool? eats;

  /// BE `eatsMeals`: các bữa của buổi còn học.
  final List<LeaveMeal> eatsMeals;

  /// BE `noticeOnly`: đơn gửi sau giờ chốt chỉ báo cô giáo (ATT-05b).
  final bool noticeOnly;

  /// BE `effectiveTo`: ngày cuối còn hiệu lực sau khi huỷ một phần; null ⇒ [to].
  final DateTime? effectiveTo;

  /// BE `skippedDates`: ngày đã qua giờ chốt khi gửi, giữ nguyên điểm danh (ATT-05b).
  final List<DateTime> skippedDates;

  /// Ngày học trong khoảng ban đầu của đơn, lấy từ `days[].date`.
  final List<DateTime> schoolDays;

  /// Ngày cuối đơn còn hiệu lực.
  DateTime get lastDay => effectiveTo ?? to;
}

/// Dữ liệu phụ huynh nhập; BE kiểm tra lại mọi thứ (ngày qua cut-off, quyền — ATT-05b, AUTH-04).
@immutable
class LeaveNoticeDraft {
  const LeaveNoticeDraft({
    required this.childId,
    required this.from,
    required this.to,
    required this.session,
    required this.reason,
    this.eats,
  });

  final String childId;
  final DateTime from;
  final DateTime to;
  final LeaveSession session;
  final String reason;

  /// Công tắc "Bé tham gia ăn" của đơn nửa buổi; null với đơn cả ngày.
  final bool? eats;
}
