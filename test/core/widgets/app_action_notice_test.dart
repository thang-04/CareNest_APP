import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/widgets/app_action_notice.dart';

void main() {
  final notice = find.text('Bạn có thông báo mới.');

  Future<ScaffoldMessengerState> pumpHost(WidgetTester tester) async {
    final key = GlobalKey<ScaffoldMessengerState>();
    await tester.pumpWidget(
      MaterialApp(scaffoldMessengerKey: key, home: const Scaffold()),
    );
    return key.currentState!;
  }

  void show(ScaffoldMessengerState messenger, VoidCallback onAction) =>
      showAppActionNotice(
        messenger,
        message: 'Bạn có thông báo mới.',
        actionLabel: 'Xem',
        onAction: onAction,
      );

  testWidgets('tự tắt sau 6 giây', (tester) async {
    final messenger = await pumpHost(tester);

    show(messenger, () {});
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    expect(notice, findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);
  });

  testWidgets('thông báo sau thay thông báo trước, không xếp hàng', (
    tester,
  ) async {
    final messenger = await pumpHost(tester);
    final opened = <int>[];

    for (final id in [1, 2, 3]) {
      show(messenger, () => opened.add(id));
      await tester.pumpAndSettle();
    }
    expect(notice, findsOneWidget);
    await tester.tap(find.text('Xem'));
    await tester.pumpAndSettle();

    expect(opened, [3]);
    expect(notice, findsNothing);
  });
}
