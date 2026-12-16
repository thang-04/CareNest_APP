import 'dart:async';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/storage/last_mode_store.dart';
import 'package:carenest_app/core/storage/secure_store.dart';
import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/routing/app_router.dart';
import 'package:carenest_app/routing/route_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../helpers/live_fakes.dart';
import '../helpers/pump_app.dart';

const base = 'POST /mobile/auth/password/';
final id = 'r' * 43;
final proof = 'p' * 43;
Map<String, Object> challenge(int wait) => {
  'requestId': id,
  'resendInSeconds': wait,
  'expiresInSeconds': 300,
  'expiresAt': '2030-01-01T00:05:00Z',
  'resendAvailableAt': '2030-01-01T00:01:00Z',
};

Future<void> tap(WidgetTester t, String label) async {
  await t.pump();
  await t.ensureVisible(find.text(label));
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

Future<(GoRouter, ScriptedApi)> start(WidgetTester t) async {
  usePhoneSize(t);
  final session = FakeLiveSession([])..account = null;
  final api = ScriptedApi(session, {
    '${base}forgot': (_) => challenge(1),
    '${base}resend': (_) => challenge(60),
    '${base}verify': (_) => {
      'resetToken': proof,
      'expiresAt': '2030-01-01T00:10:00Z',
    },
    '${base}reset': (_) => null,
  });
  final router = buildAppRouter(
    enablePreview: false,
    session: session,
    api: api,
    signInWithPassword: (_, _) async {},
    signOut: session.signOut,
    modeStore: LastModeStore(MemorySecureStore(), env: 'test'),
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
  );
  await t.pumpAndSettle();
  await tap(t, 'Quên mật khẩu?');
  expect(router.state.uri.toString(), RoutePaths.forgotPassword);
  return (router, api);
}

Future<void> send(WidgetTester t) async {
  await t.enterText(find.byType(TextField), ' staff@example.invalid ');
  await tap(t, 'Gửi mã OTP');
}

void main() {
  testWidgets('Unavailable server keeps the form and never opens Keycloak', (
    t,
  ) async {
    final (router, api) = await start(t);
    api.routes['${base}forgot'] = (_) => throw ApiFailure(503, '', 1013);
    await send(t);
    expect(find.textContaining('Chưa thể khôi phục'), findsOneWidget);
    expect(router.state.uri.toString(), RoutePaths.forgotPassword);
    expect(api.calls.where((call) => call.startsWith(base)), hasLength(1));
    expect(find.text('Gửi mã OTP'), findsOneWidget);
  });

  testWidgets(
    'SMS, resend limit and password rejection keep the current step',
    (t) async {
      final (_, api) = await start(t);
      await t.enterText(find.byType(TextField), '0900000012');
      await tap(t, 'Gửi mã OTP');
      expect(find.textContaining('qua SMS'), findsOneWidget);
      await t.pump(const Duration(seconds: 2));
      api.routes['${base}resend'] = (_) => throw ApiFailure(429, '', 1007);
      await t.enterText(find.byType(TextField), '001234');
      await tap(t, 'Gửi lại mã');
      expect(find.textContaining('Vui lòng chờ'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        '001234',
      );
      await tap(t, 'Xác nhận mã');
      api.routes['${base}reset'] = (_) => throw ApiFailure(400, '', 1021);
      for (final index in [0, 1]) {
        await t.enterText(find.byType(TextField).at(index), '0900000012');
      }
      await tap(t, 'Lưu mật khẩu');
      expect(find.textContaining('không được trùng'), findsOneWidget);
      expect(find.text('Lưu mật khẩu'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap(t, 'Quên mật khẩu?');
      expect(find.text('Gửi mã OTP'), findsOneWidget);
      expect(
        t.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
    },
  );

  testWidgets('Timeout and malformed data never advance or retry silently', (
    t,
  ) async {
    final (_, api) = await start(t);
    api.routes['${base}forgot'] = (_) => throw TimeoutException('offline');
    await send(t);
    expect(find.textContaining('kiểm tra mạng'), findsOneWidget);
    expect(api.calls.where((c) => c.startsWith(base)), hasLength(1));
    api.routes['${base}forgot'] = (_) => {'requestId': 'invalid'};
    await tap(t, 'Gửi mã OTP');
    expect(find.textContaining('dữ liệu không hợp lệ'), findsOneWidget);
    expect(find.text('Xác thực OTP'), findsNothing);
  });

  testWidgets('Live recovery stays in App and clears the stack on success', (
    t,
  ) async {
    final (router, api) = await start(t);
    final bodies = <Object?>[];
    for (final key in api.routes.keys.toList()) {
      final reply = api.routes[key]!;
      api.routes[key] = (body) {
        bodies.add(body);
        return reply(body);
      };
    }
    await send(t);
    expect(find.text('Xác thực OTP'), findsOneWidget);
    await t.enterText(find.byType(TextField), '012345');
    await t.pump(const Duration(seconds: 2));
    await tap(t, 'Gửi lại mã');
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    await t.enterText(find.byType(TextField), '000123');
    await tap(t, 'Xác nhận mã');
    expect(router.state.uri.toString(), RoutePaths.forgotPassword);
    for (final field in [0, 1]) {
      await t.enterText(find.byType(TextField).at(field), 'sample-pass');
    }
    await tap(t, 'Lưu mật khẩu');
    expect(router.state.uri.toString(), RoutePaths.login);
    expect(router.canPop(), isFalse);
    expect(find.textContaining('Đã đặt lại mật khẩu'), findsOneWidget);
    expect(bodies, [
      {'identifier': 'staff@example.invalid'},
      {'requestId': id},
      {'requestId': id, 'otp': '000123'},
      {
        'token': proof,
        'newPassword': 'sample-pass', // carenest:allow-secret — dữ liệu giả
        'confirmPassword': 'sample-pass', // carenest:allow-secret — dữ liệu giả
      },
    ]);
  });

  testWidgets('Wrong OTP stays on form, expired request starts over', (
    t,
  ) async {
    final (_, api) = await start(t);
    await send(t);
    api.routes['${base}verify'] = (_) => throw ApiFailure(400, '', 1006);
    await t.enterText(find.byType(TextField), '000123');
    await tap(t, 'Xác nhận mã');
    expect(find.textContaining('không đúng hoặc đã hết hạn'), findsOneWidget);
    api.routes['${base}verify'] = (_) => throw ApiFailure(409, '', 1008);
    await t.enterText(find.byType(TextField), '000124');
    await tap(t, 'Xác nhận mã');
    expect(find.text('Gửi mã OTP'), findsOneWidget);
    expect(find.textContaining('hết hiệu lực'), findsOneWidget);
  });

  testWidgets('Pending send cannot be repeated or advance after back', (
    t,
  ) async {
    final (router, api) = await start(t);
    final pending = Completer<Object?>();
    api.routes['${base}forgot'] = (_) => pending.future;
    await t.enterText(find.byType(TextField), '0900000012');
    await t.tap(find.text('Gửi mã OTP'));
    await t.tap(find.text('Gửi mã OTP'));
    await t.pump();
    expect(api.calls.where((call) => call.startsWith(base)), hasLength(1));
    router.pop();
    await t.pumpAndSettle();
    pending.complete(challenge(1));
    await t.pumpAndSettle();
    expect(router.state.uri.path, RoutePaths.login);
    expect(t.takeException(), isNull);
  });
}
