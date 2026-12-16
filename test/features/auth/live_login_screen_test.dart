import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carenest_app/core/integration/mobile_auth_gateway.dart';
import 'package:carenest_app/features/auth/presentation/screens/live_login_screen.dart';

void main() {
  testWidgets('login stays in App and sends form values to gateway', (
    tester,
  ) async {
    String? identifier;
    String? password;
    await tester.pumpWidget(
      MaterialApp(
        home: LiveLoginScreen(
          signInWithPassword: (id, secret) async {
            identifier = id;
            password = secret;
          },
        ),
      ),
    );

    expect(find.text('Số điện thoại'), findsOneWidget);
    expect(find.text('Mật khẩu'), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).keyboardType,
      TextInputType.text,
    );
    await tester.enterText(find.byType(TextField).at(0), '0912345678');
    await tester.enterText(find.byType(TextField).at(1), 'example-password');
    await tester.tap(find.text('Đăng nhập').last);
    await tester.pump();

    expect(identifier, '0912345678');
    expect(password, 'example-password');
  });

  testWidgets('temporary password opens setup form in App', (tester) async {
    var loginCount = 0;
    String? setupToken;
    String? newPassword;
    await tester.pumpWidget(
      MaterialApp(
        home: LiveLoginScreen(
          signInWithPassword: (id, secret) async {
            loginCount++;
            if (loginCount == 1) {
              throw PasswordSetupRequired(
                'one-use-token',
                DateTime.now().add(const Duration(minutes: 10)),
              );
            }
          },
          setupPassword: (token, secret) async {
            setupToken = token;
            newPassword = secret;
          },
        ),
      ),
    );
    await tester.enterText(find.byType(TextField).at(0), '0912345678');
    await tester.enterText(find.byType(TextField).at(1), 'temporary');
    await tester.tap(find.text('Đăng nhập').last);
    await tester.pump();

    expect(find.text('Đặt mật khẩu mới'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'new-password-123');
    await tester.enterText(find.byType(TextField).at(2), 'new-password-123');
    await tester.ensureVisible(find.text('Đặt mật khẩu mới').last);
    await tester.tap(find.text('Đặt mật khẩu mới').last);
    await tester.pump();

    expect(setupToken, 'one-use-token');
    expect(newPassword, 'new-password-123');
    expect(loginCount, 2);
  });
}
