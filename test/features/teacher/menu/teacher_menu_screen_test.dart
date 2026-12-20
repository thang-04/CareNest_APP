import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/features/parent/parent_menu/presentation/screens/weekly_menu_screen.dart';
import 'package:carenest_app/routing/route_paths.dart';

import '../../../routing/app_router_test.dart' show pumpRouter;

void main() {
  testWidgets('NUT-36: thực đơn giáo viên dùng giao diện tuần như phụ huynh', (
    tester,
  ) async {
    final router = await pumpRouter(tester, enablePreview: true);
    router.go(RoutePaths.teacherMenu);
    await tester.pumpAndSettle();

    expect(find.byType(WeeklyMenuScreen), findsOneWidget);
    expect(find.text('Thực đơn\ntừ 12/10 đến 16/10/2026'), findsOneWidget);
    expect(find.byTooltip('Tuần trước'), findsOneWidget);
    expect(find.byTooltip('Tuần sau'), findsOneWidget);
    expect(find.text('Bữa trưa'), findsOneWidget);
    // NUT-23: màn theo lớp, không cảnh báo theo trẻ
    expect(find.textContaining('bé đã khai dị ứng'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Chỉ xem thực đơn đã công bố.'),
      300,
    );
    expect(find.textContaining('phụ huynh đã khai'), findsNothing);
  });
}
