import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/routing/notification_targets.dart';
import 'package:carenest_app/routing/route_paths.dart';

void main() {
  test('PAR-07: loại thông báo của bé mở đúng màn kèm bé', () {
    final cases = {
      'HEALTH_RESULT_PUBLISHED': RoutePaths.parentHealthBook,
      'HEALTH_RESULT_UPDATED': RoutePaths.parentHealthBook,
      'HEALTH_TREND_APPROVED': RoutePaths.parentHealthBook,
      'CHILD_EVALUATION_CONFIRMED': RoutePaths.parentEvaluation,
      'THEME_EVALUATION_CONFIRMED': RoutePaths.parentEvaluation,
      'WEEKLY_COMMENT_SENT': RoutePaths.parentEvaluation,
      'REWARD_LIST_UPDATED': RoutePaths.parentRewards,
      'LEAVE_REQUEST_CHANGED': RoutePaths.parentLeaveNotices,
      'CHILD_PICKED_UP': RoutePaths.parentAttendance,
      'DAILY_HEALTH_NOTED': RoutePaths.parentAttendance,
    };
    for (final MapEntry(key: type, value: path) in cases.entries) {
      final target = parentNotificationTarget(type, '5');
      expect(target, isNotNull, reason: type);
      final uri = Uri.parse(target!.path);
      expect(uri.path, path, reason: type);
      expect(uri.queryParameters, {
        'child': '5',
        if (path == RoutePaths.parentHealthBook) 'tab': 'rounds',
      }, reason: type);
      expect(target.label, isNotEmpty, reason: type);
    }
  });

  test('ATT-06: trường đổi giờ mở tab Giờ của trường, không cần bé', () {
    final target = parentNotificationTarget('CUTOFF_CHANGED', null);
    expect(target?.label, 'Xem giờ của trường');
    expect(target?.path, '${RoutePaths.parentActivities}?tab=school');
    // Nhân viên bếp cũng nhận loại này nhưng App bếp không có màn tương ứng
    expect(kitchenNotificationTarget('CUTOFF_CHANGED'), isNull);
  });

  test('loại khác hoặc thiếu bé ⇒ không có nút', () {
    expect(parentNotificationTarget('SCHOOL_ANNOUNCEMENT', '5'), isNull);
    expect(parentNotificationTarget('HEALTH_RESULT_PUBLISHED', null), isNull);
    expect(parentNotificationTarget(null, '5'), isNull);
  });

  test(
    'bếp: suất đã xác nhận mở Suất ăn theo lớp, đổi thực đơn mở tab Thực đơn',
    () {
      expect(
        kitchenNotificationTarget('MEAL_COUNT_CONFIRMED')?.path,
        RoutePaths.kitchenMeals,
      );
      expect(
        kitchenNotificationTarget('MENU_CHANGED')?.path,
        RoutePaths.kitchenMenu,
      );
      expect(kitchenNotificationTarget('SCHOOL_ANNOUNCEMENT'), isNull);
    },
  );

  test(
    'đổi thực đơn: mở đúng ngày bị sửa từ link BE, bỏ qua tham số sai dạng',
    () {
      const link = '/kitchen/published-menu?date=2026-12-23';
      expect(
        kitchenNotificationTarget('MENU_CHANGED', link: link)?.path,
        '${RoutePaths.kitchenMenu}?date=2026-12-23',
      );
      // Phụ huynh: thực đơn không gắn bé vẫn có nút mở
      expect(
        parentNotificationTarget('MENU_CHANGED', null, link: link)?.path,
        '${RoutePaths.parentMenu}?date=2026-12-23',
      );
      expect(
        kitchenNotificationTarget(
          'MENU_CHANGED',
          link: '/x?date=../../a',
        )?.path,
        RoutePaths.kitchenMenu,
      );
    },
  );
}
