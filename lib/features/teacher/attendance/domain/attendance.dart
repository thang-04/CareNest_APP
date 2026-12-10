import 'package:flutter/foundation.dart';

/// Lớp được phân công (AUTH-03) — danh sách do BE trả.
@immutable
class ClassSummary {
  const ClassSummary({
    required this.id,
    required this.name,
    required this.campusName,
    required this.childCount,
  });

  final String id;
  final String name;
  final String campusName;
  final int childCount;
}

/// Trạng thái điểm danh một trẻ (ATT-01). Mã thật theo hợp đồng BE khi có endpoint.
enum AttendanceStatus { present, excused, unexcused, notRecorded }

/// Bữa trong ngày — khớp enum BE `MealSession`.
enum MealSession {
  morning('MORNING', 'Sáng'),
  lunch('LUNCH', 'Trưa'),
  afternoon('AFTERNOON', 'Xế');

  const MealSession(this.code, this.label);
  final String code;
  final String label;

  bool get isAfternoon => this == afternoon;
}

/// Trạng thái sổ báo ăn một bữa (BE `ClassMealCountResponse.Meal`, NUT-02/03).
enum MealCountStatus { open, pending, confirmed, needsReconfirmation, unknown }

/// Số suất một bữa của lớp do BE tính; APP chỉ hiển thị (NUT-01).
@immutable
class ClassMealCount {
  const ClassMealCount({
    required this.session,
    required this.servings,
    required this.status,
  });

  final MealSession session;
  final int servings;
  final MealCountStatus status;
}

/// Buổi trong đơn nghỉ / bản ghi — khớp enum BE `LeavePart`.
enum DayPartCode {
  fullDay('FULL_DAY', 'Cả ngày'),
  morning('MORNING', 'Buổi sáng'),
  afternoon('AFTERNOON', 'Buổi chiều');

  const DayPartCode(this.code, this.label);
  final String code;
  final String label;

  static DayPartCode? fromCode(Object? code) =>
      DayPartCode.values.where((part) => part.code == code).firstOrNull;
}

/// Đơn nghỉ phụ huynh còn hiệu lực hôm đó — BE `LeaveRequestDtos.LeaveTag`; chỉ để xem.
@immutable
class LeaveNotice {
  const LeaveNotice({
    required this.fromDate,
    required this.toDate,
    this.reason = '',
    this.part = DayPartCode.fullDay,
    this.eats,
    this.eatsMeals = const [],
    this.noticeOnly = false,
  });

  final DateTime fromDate;
  final DateTime toDate;
  final String reason;
  final DayPartCode part;

  /// null = đơn không hỏi "trẻ tham gia ăn" (cả ngày hoặc buổi còn học không có bữa).
  final bool? eats;
  final List<MealSession> eatsMeals;

  /// Báo nghỉ chiều sau giờ chốt: chỉ thông báo cho lớp, không đổi điểm danh.
  final bool noticeOnly;

  bool get isHalfDay => !noticeOnly && part != DayPartCode.fullDay;
}

/// Tóm tắt sức khỏe trong ngày của trẻ trên sổ điểm danh — BE `HealthSummary` (chỉ hiển thị).
@immutable
class KidHealthBrief {
  const KidHealthBrief({
    this.checked = false,
    this.noted = false,
    this.temperature,
  });

  final bool checked;

  /// Lần ghi mới nhất GV chọn "Có dấu hiệu".
  final bool noted;
  final double? temperature;
}

/// Một dòng nhập: Có mặt / Vắng + ăn từng bữa (UC50). Dạng như BE `SaveAttendanceRequest.Entry`
/// `{childId, status, meals: Map<MealSession, Boolean>}`.
@immutable
class KidAttendance {
  const KidAttendance({
    required this.childId,
    required this.fullName,
    required this.status,
    this.meals = const {},
    this.code,
    this.hasAllergy = false,
    this.mealRegistered = true,
    this.leave,
    this.absentPart,
    this.absentPartUnexcused = false,
    this.health = const KidHealthBrief(),
  });

  final String childId;
  final String fullName;
  final AttendanceStatus status;

  /// Bữa trẻ ăn tại trường; chỉ có nghĩa khi Có mặt.
  final Map<MealSession, bool> meals;

  /// Mã trẻ nếu BE trả (sổ lớp hiện chưa có field này).
  final String? code;

  /// Hồ sơ có khai báo dị ứng — BE `ChildBrief.hasAllergy`.
  final bool hasAllergy;

  /// BE `ChildBrief.mealRegistered`: false = trẻ không báo ăn.
  final bool mealRegistered;
  final LeaveNotice? leave;

  /// Buổi vắng trong chuyên cần (BE `RecordView.absentPart`), gồm cả trả sớm.
  final DayPartCode? absentPart;
  final bool absentPartUnexcused;
  final KidHealthBrief health;

  bool get hasLeaveNotice => leave != null;

  bool get hasSavedMorningLeave =>
      absentPart == DayPartCode.morning &&
      leave?.isHalfDay == true &&
      leave?.part == DayPartCode.morning;

  bool get canEditMealBeforeCutoff =>
      status == AttendanceStatus.present ||
      (status == AttendanceStatus.excused && hasSavedMorningLeave);

  List<MealSession> mealSessionsFor(
    List<MealSession> classSessions, {
    bool savedRecord = false,
  }) {
    final halfDay = !savedRecord && leave?.isHalfDay == true ? leave : null;
    if (halfDay != null && halfDay.eatsMeals.isNotEmpty) {
      return classSessions.where(halfDay.eatsMeals.contains).toList();
    }
    // PCK-04: trả sớm đổi chuyên cần nhưng giữ nguyên các bữa đã ghi.
    final part = savedRecord ? absentPart : halfDay?.part;
    return switch (part) {
      DayPartCode.morning => classSessions.where((s) => s.isAfternoon).toList(),
      DayPartCode.afternoon =>
        classSessions.where((s) => !s.isAfternoon).toList(),
      _ => classSessions,
    };
  }

  /// Trạng thái nhập trên APP: trẻ có mặt và được chọn tham gia ít nhất một bữa.
  bool get eatsAtSchool =>
      status == AttendanceStatus.present && meals.values.any((eats) => eats);

  bool get isAbsent =>
      status == AttendanceStatus.excused ||
      status == AttendanceStatus.unexcused;

  /// Buổi có mặt BE ghi (đã trừ buổi nghỉ theo đơn); chỉ hiển thị.
  DayPartCode? get presentPart {
    if (status != AttendanceStatus.present) return null;
    return switch (absentPart) {
      DayPartCode.morning => DayPartCode.afternoon,
      DayPartCode.afternoon => DayPartCode.morning,
      _ => DayPartCode.fullDay,
    };
  }

  KidAttendance copyWith({
    AttendanceStatus? status,
    Map<MealSession, bool>? meals,
    (DayPartCode?, bool)? absence,
  }) {
    return KidAttendance(
      childId: childId,
      fullName: fullName,
      status: status ?? this.status,
      meals: meals ?? this.meals,
      code: code,
      hasAllergy: hasAllergy,
      mealRegistered: mealRegistered,
      leave: leave,
      absentPart: absence == null ? absentPart : absence.$1,
      absentPartUnexcused: absence?.$2 ?? absentPartUnexcused,
      health: health,
    );
  }

  /// Khác bản đã lưu ở trạng thái hoặc bữa ăn ⇒ cần gửi lại.
  bool changedFrom(KidAttendance saved) {
    if (status == AttendanceStatus.notRecorded) return false;
    if (status != saved.status) return true;
    return !mapEquals(_trueMeals(meals), _trueMeals(saved.meals));
  }

  static Map<MealSession, bool> _trueMeals(Map<MealSession, bool> meals) => {
    for (final entry in meals.entries)
      if (entry.value) entry.key: true,
  };
}

@immutable
class AttendanceSheet {
  const AttendanceSheet({
    required this.classSummary,
    required this.date,
    required this.kids,
    this.mealSessions = MealSession.values,
    this.lockAt,
    this.canRecord = true,
    this.locked = false,
    this.schoolDay = true,
    this.today,
    this.baseLocked = false,
    this.reopened = false,
    this.now,
    this.serverTime,
    this.unlockUntil,
    this.afternoonStart,
    this.latestAfternoonArrival,
  });

  final ClassSummary classSummary;
  final DateTime date;
  final List<KidAttendance> kids;

  /// Các bữa nhóm tuổi của lớp được ăn — BE `ClassAttendanceResponse.mealSessions`.
  final List<MealSession> mealSessions;

  /// Giờ khoá nhập BE trả (cut-off); APP chỉ hiển thị, không tự khoá theo giờ máy.
  final String? lockAt;

  /// BE `ClassAttendanceResponse.canRecord` (quyền ATTENDANCE_RECORD, lớp được phân công).
  final bool canRecord;

  /// BE `DayInfoResponse.locked` — quá giờ khóa và chưa được PHT mở lại (ATT-06, ATT-08).
  final bool locked;

  /// BE `DayInfoResponse.schoolDay`.
  final bool schoolDay;

  /// BE `DayInfoResponse.today` (ngày hôm nay theo giờ trường).
  final DateTime? today;
  final bool baseLocked;
  final bool reopened;
  final String? now;
  final DateTime? serverTime;
  final DateTime? unlockUntil;

  Duration? get nextAttendanceChange {
    if (!canRecord || !schoolDay || !isToday || now == null) return null;
    final instant = serverTime;
    Duration timeOfDay(String value) {
      final parts = value.split(':');
      return Duration(
        hours: int.parse(parts.first),
        minutes: int.parse(parts[1]),
      );
    }

    final current =
        timeOfDay(now!) +
        Duration(
          seconds: instant?.second ?? 0,
          milliseconds: instant?.millisecond ?? 0,
        );
    final delays = <Duration>[
      for (final time in [lockAt, afternoonStart, latestAfternoonArrival])
        if (time != null) timeOfDay(time) - current,
      if (instant != null && unlockUntil != null)
        unlockUntil!.difference(instant),
    ]..removeWhere((delay) => delay <= Duration.zero);
    delays.sort();
    return delays.firstOrNull;
  }

  final String? afternoonStart;
  final String? latestAfternoonArrival;

  bool get isToday => today == date;

  bool canMarkArrived(KidAttendance kid) {
    if (!canRecord || !schoolDay) return false;
    final awaiting =
        (kid.absentPart == DayPartCode.morning && kid.isAbsent) ||
        (kid.absentPart == null && kid.status == AttendanceStatus.unexcused);
    final time = now;
    final start = afternoonStart;
    final end = latestAfternoonArrival;
    return awaiting &&
        (reopened ||
            (isToday &&
                baseLocked &&
                time != null &&
                start != null &&
                end != null &&
                time.compareTo(start) >= 0 &&
                time.compareTo(end) < 0));
  }

  bool canCorrectFullDay(KidAttendance kid) =>
      canRecord &&
      schoolDay &&
      reopened &&
      kid.status == AttendanceStatus.present &&
      kid.absentPart == DayPartCode.morning &&
      kid.absentPartUnexcused;

  bool canCorrectMeals(KidAttendance kid) =>
      canRecord &&
      schoolDay &&
      isToday &&
      baseLocked &&
      reopened &&
      kid.status == AttendanceStatus.present &&
      kid.mealRegistered &&
      kid.mealSessionsFor(mealSessions, savedRecord: true).isNotEmpty;

  /// Như Web: chỉ sửa khi có quyền, là ngày học và chưa khóa.
  bool get editable => canRecord && schoolDay && !locked;
}
