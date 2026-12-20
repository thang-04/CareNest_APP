import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/features/shared/account/domain/account_profile.dart';
import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';
import 'package:carenest_app/features/shared/notifications/presentation/push_opt_in.dart';
import 'package:carenest_app/features/shared/notifications/presentation/screens/notifications_screen.dart';

import '../../../helpers/pump_app.dart';

Future<void> _pump(
  WidgetTester tester,
  ValueNotifier<PushAccess?> access, {
  Future<bool> Function()? enable,
  Widget? home,
}) async {
  usePhoneSize(tester);
  await tester.pumpWidget(
    PushOptInScope(
      access: access,
      enable: enable ?? () async => false,
      child: MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body:
              home ?? NotificationsScreen(role: AppRole.parent, onOpen: (_) {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('tab Thông báo: bấm Bật mới xin quyền, bật xong thẻ biến mất', (
    tester,
  ) async {
    final access = ValueNotifier<PushAccess?>(PushAccess.askable);
    var asked = 0;
    await _pump(
      tester,
      access,
      enable: () async {
        asked++;
        access.value = null;
        return true;
      },
    );
    expect(asked, 0);
    await tester.tap(find.text('Bật thông báo'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text('Bật thông báo'), findsNothing);
    expect(find.text('Thông báo'), findsOneWidget);
  });

  testWidgets('iPhone trong tab Safari: hướng dẫn thêm, không có nút Bật', (
    tester,
  ) async {
    await _pump(tester, ValueNotifier(PushAccess.needsInstall));
    expect(find.textContaining('Thêm vào Màn hình chính'), findsOneWidget);
    expect(find.text('Bật thông báo'), findsNothing);
  });

  testWidgets('quyền bị chặn: chỉ cách mở lại, không có nút Bật', (
    tester,
  ) async {
    await _pump(tester, ValueNotifier(PushAccess.blocked));
    expect(find.textContaining('đang chặn thông báo'), findsOneWidget);
    expect(find.text('Bật thông báo'), findsNothing);
  });

  testWidgets('đã cho phép nhưng đăng ký lỗi: cho thử lại', (tester) async {
    await _pump(tester, ValueNotifier(PushAccess.granted));
    expect(find.text('Chưa bật được thông báo'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
  });

  testWidgets('bản Android không có thẻ', (tester) async {
    await _pump(tester, ValueNotifier(null));
    expect(find.text('Bật thông báo'), findsNothing);
  });

  testWidgets('lời mời sau đăng nhập: Để sau đóng lại, bật xong tự đóng', (
    tester,
  ) async {
    final access = ValueNotifier<PushAccess?>(PushAccess.askable);
    var asked = 0;
    await _pump(
      tester,
      access,
      enable: () async {
        asked++;
        access.value = null;
        return true;
      },
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => showPushOptInSheet(context),
          child: const Text('mở'),
        ),
      ),
    );
    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Để sau'));
    await tester.pumpAndSettle();
    expect(asked, 0);
    expect(find.text('Để sau'), findsNothing);

    await tester.tap(find.text('mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bật thông báo'));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text('Để sau'), findsNothing);
    expect(find.text('mở'), findsOneWidget);
  });
}
