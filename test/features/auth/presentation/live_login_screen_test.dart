import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/features/auth/presentation/screens/live_login_screen.dart';

import '../../../helpers/pump_app.dart';

Future<void> _pump(WidgetTester tester, {VoidCallback? onActivate}) async {
  usePhoneSize(tester);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: LiveLoginScreen(signIn: () async {}, onActivate: onActivate),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('login_showsSchool_newAccountLink_andVersion', (tester) async {
    var activated = false;
    await _pump(tester, onActivate: () => activated = true);

    expect(find.text('Trường Mầm non Thượng Hồng'), findsOneWidget);
    expect(find.textContaining('mã 6 số'), findsNothing);
    expect(find.text('Phiên bản v1.0.0'), findsOneWidget);
    expect(find.textContaining('trang đăng nhập bảo mật'), findsNothing);
    await tester.tap(find.text('Kích hoạt tài khoản mới'));
    expect(activated, isTrue);
  });

  testWidgets('login_withoutActivation_hidesLink', (tester) async {
    await _pump(tester);

    expect(find.text('Kích hoạt tài khoản mới'), findsNothing);
  });

  testWidgets('login_largeText_scrollsWithoutOverflow', (tester) async {
    usePhoneSize(tester, textScale: 2);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: LiveLoginScreen(
          signIn: () async {},
          onActivate: () {},
          notice: 'Phiên đăng nhập đã hết. Vui lòng đăng nhập lại.',
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
  });
}
