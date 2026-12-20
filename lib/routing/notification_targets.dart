import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/routing/route_paths.dart';

/// Nút mở màn trong chi tiết thông báo của phụ huynh (PAR-07, plan 2026-11-25 AC-4): loại BE
/// `NotificationType` + bé ⇒ màn của bé. Loại khác hoặc thiếu bé ⇒ null (không có nút).
({String label, String path})? parentNotificationTarget(
  String? type,
  String? childId, {
  String? link,
  String? body,
  DateTime? sentAt,
}) {
  // Thực đơn là của trường, không gắn bé: mở tab Thực đơn đúng ngày BE gửi kèm
  if (type == 'MENU_CHANGED' || type == 'MENU_PUBLISHED') {
    return (
      label: 'Xem thực đơn',
      path: _withDate(RoutePaths.parentMenu, link, childId: childId),
    );
  }
  // ATT-06: giờ của trường cũng không gắn bé ⇒ mở theo bé đầu tiên
  if (type == 'CUTOFF_CHANGED') {
    return (
      label: 'Xem giờ của trường',
      path: '${RoutePaths.parentActivities}?tab=school',
    );
  }
  if (childId == null || childId.isEmpty) return null;
  // HLT-14: BE không gửi ngày riêng ⇒ đọc ngày trong nội dung; trường bỏ ngày khỏi câu chữ ⇒ ngày gửi
  if (type == 'DAILY_HEALTH_NOTED') {
    return (
      label: 'Xem sức khỏe',
      path: Uri(
        path: RoutePaths.parentHealthBook,
        queryParameters: {
          'child': childId,
          'tab': 'daily',
          'date': ?_bodyDate(body) ?? (sentAt == null ? null : apiDate(sentAt)),
        },
      ).toString(),
    );
  }
  final (label, path) = switch (type) {
    'HEALTH_RESULT_PUBLISHED' ||
    'HEALTH_RESULT_UPDATED' ||
    'HEALTH_TREND_APPROVED' => ('Xem sức khỏe', RoutePaths.parentHealthBook),
    'CHILD_EVALUATION_CONFIRMED' ||
    'THEME_EVALUATION_CONFIRMED' ||
    'WEEKLY_COMMENT_SENT' => (
      'Xem đánh giá của bé',
      RoutePaths.parentEvaluation,
    ),
    'REWARD_LIST_UPDATED' => ('Xem khen thưởng', RoutePaths.parentRewards),
    'LEAVE_REQUEST_CHANGED' => (
      'Xem đơn xin nghỉ',
      RoutePaths.parentLeaveNotices,
    ),
    'CHILD_PICKED_UP' => ('Xem điểm danh của bé', RoutePaths.parentAttendance),
    _ => (null, null),
  };
  if (label == null || path == null) return null;
  if (path == RoutePaths.parentHealthBook) {
    return (
      label: label,
      path: Uri(
        path: path,
        queryParameters: {'child': childId, 'tab': 'rounds'},
      ).toString(),
    );
  }
  return (label: label, path: RoutePaths.withChild(path, childId));
}

/// Nút mở màn trong chi tiết thông báo của bếp: suất đã xác nhận ⇒ Suất ăn theo lớp; thực đơn đổi ⇒
/// tab Thực đơn. BE `link` (vd. `/kitchen/meal-count`) là đường dẫn Web nên App không dùng.
({String label, String path})? kitchenNotificationTarget(
  String? type, {
  String? link,
}) => switch (type) {
  'MEAL_COUNT_CONFIRMED' => (
    label: 'Xem suất ăn theo lớp',
    path: RoutePaths.kitchenMeals,
  ),
  'MENU_CHANGED' || 'MENU_PUBLISHED' => (
    label: 'Xem thực đơn',
    path: _withDate(RoutePaths.kitchenMenu, link),
  ),
  _ => null,
};

/// Ngày `date=YYYY-MM-DD` trong link BE (vd. `/kitchen/published-menu?date=2026-12-23`); chỉ nhận đúng dạng ngày.
String? notificationDate(String? link) {
  if (link == null) return null;
  final date = Uri.tryParse(link)?.queryParameters['date'];
  return date != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)
      ? date
      : null;
}

/// Ngày `dd/MM/yyyy` đầu tiên trong nội dung, trả về dạng `YYYY-MM-DD`.
String? _bodyDate(String? body) {
  final match = RegExp(r'\b(\d{2})/(\d{2})/(\d{4})\b').firstMatch(body ?? '');
  return match == null ? null : '${match[3]}-${match[2]}-${match[1]}';
}

String _withDate(String path, String? link, {String? childId}) {
  final params = {
    if (childId != null && childId.isNotEmpty) 'child': childId,
    'date': ?notificationDate(link),
  };
  return params.isEmpty
      ? path
      : Uri(path: path, queryParameters: params).toString();
}
