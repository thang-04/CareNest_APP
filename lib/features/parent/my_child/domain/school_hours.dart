import 'package:flutter/foundation.dart';

/// Một mốc trong ngày ở trường. [isLimit]: qua giờ này trường không nhận bé.
@immutable
class SchoolMilestone {
  const SchoolMilestone(
    this.time,
    this.title, {
    this.note,
    this.isLimit = false,
  });

  final String time;
  final String title;
  final String? note;
  final bool isLimit;
}

/// Mười mốc giờ chung toàn trường (ATT-06), dạng "HH:mm".
@immutable
class SchoolTimes {
  const SchoolTimes({
    required this.dropoffOpenFrom,
    required this.morningStart,
    required this.morningCutoff,
    required this.morningEnd,
    required this.afternoonStart,
    required this.latestAfternoonArrival,
    required this.fullDayPickupFrom,
    required this.pickupStart,
    required this.pickupEnd,
    required this.afternoonEnd,
  });

  final String dropoffOpenFrom;
  final String morningStart;

  /// Giờ chốt điểm danh và báo ăn: hết giờ nhận bé buổi sáng.
  final String morningCutoff;
  final String morningEnd;
  final String afternoonStart;

  /// ATT-13: giờ đến muộn nhất của bé nghỉ buổi sáng.
  final String latestAfternoonArrival;

  /// PCK-04: đón từ giờ này bé được tính đủ ngày học.
  final String fullDayPickupFrom;
  final String pickupStart;
  final String pickupEnd;
  final String afternoonEnd;

  /// Các mốc theo thứ tự giờ; mốc trùng giờ và cùng nghĩa với phụ huynh thì gộp một dòng.
  List<SchoolMilestone> get milestones {
    const halfDayNote = 'Đón trước giờ này, bé được tính nửa ngày học.';
    final sameFullDay = fullDayPickupFrom == pickupStart;
    final sameEnd = pickupEnd == afternoonEnd;
    final items = [
      SchoolMilestone(dropoffOpenFrom, 'Trường mở cửa đón bé'),
      SchoolMilestone(morningStart, 'Bắt đầu buổi sáng'),
      SchoolMilestone(
        morningCutoff,
        'Hết giờ nhận bé buổi sáng',
        note: 'Sau giờ này trường không nhận bé đến muộn.',
        isLimit: true,
      ),
      SchoolMilestone(morningEnd, 'Kết thúc buổi sáng'),
      SchoolMilestone(afternoonStart, 'Bắt đầu buổi chiều'),
      SchoolMilestone(
        latestAfternoonArrival,
        'Hết giờ nhận bé buổi chiều',
        note:
            'Áp dụng khi bé nghỉ buổi sáng. Không đến trước giờ này, bé được ghi vắng cả ngày.',
        isLimit: true,
      ),
      if (!sameFullDay)
        SchoolMilestone(
          fullDayPickupFrom,
          'Từ giờ này bé được tính đủ ngày học',
          note: halfDayNote,
        ),
      SchoolMilestone(
        pickupStart,
        'Bắt đầu trả bé',
        note: sameFullDay ? halfDayNote : null,
      ),
      if (!sameEnd) SchoolMilestone(pickupEnd, 'Kết thúc trả bé'),
      SchoolMilestone(
        afternoonEnd,
        sameEnd ? 'Kết thúc buổi chiều và giờ trả bé' : 'Kết thúc buổi chiều',
      ),
    ];
    // List.sort không giữ thứ tự mốc trùng giờ ⇒ so thêm vị trí
    final order = [for (final (index, item) in items.indexed) (index, item)]
      ..sort((a, b) {
        final byTime = a.$2.time.compareTo(b.$2.time);
        return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
      });
    return [for (final (_, item) in order) item];
  }

  /// Các giờ khác nhau khi chuyển sang [next]; cùng câu chữ với thông báo BE gửi phụ huynh.
  List<String> changesTo(SchoolTimes next) => [
    for (final (label, before, after) in [
      ('Trường mở cửa đón bé', dropoffOpenFrom, next.dropoffOpenFrom),
      ('Bắt đầu buổi sáng', morningStart, next.morningStart),
      ('Hết giờ nhận bé buổi sáng', morningCutoff, next.morningCutoff),
      ('Kết thúc buổi sáng', morningEnd, next.morningEnd),
      ('Bắt đầu buổi chiều', afternoonStart, next.afternoonStart),
      (
        'Hết giờ nhận bé buổi chiều',
        latestAfternoonArrival,
        next.latestAfternoonArrival,
      ),
      (
        'Đón từ giờ này tính đủ ngày',
        fullDayPickupFrom,
        next.fullDayPickupFrom,
      ),
      ('Bắt đầu trả bé', pickupStart, next.pickupStart),
      ('Kết thúc trả bé', pickupEnd, next.pickupEnd),
      ('Kết thúc buổi chiều', afternoonEnd, next.afternoonEnd),
    ])
      if (before != after) '$label: $before đổi thành $after',
  ];
}

/// Lịch đổi giờ gần nhất nhà trường đã hẹn.
@immutable
class SchoolHoursChange {
  const SchoolHoursChange({required this.effectiveFrom, required this.times});

  final DateTime effectiveFrom;
  final SchoolTimes times;
}

/// Giờ của trường đang áp dụng hôm nay.
@immutable
class SchoolHours {
  const SchoolHours({required this.times, this.effectiveFrom, this.upcoming});

  final SchoolTimes times;

  /// null ⇒ trường chưa cấu hình giờ (BE trả giờ mặc định).
  final DateTime? effectiveFrom;
  final SchoolHoursChange? upcoming;
}
