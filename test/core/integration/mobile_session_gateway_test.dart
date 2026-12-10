import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:carenest_app/core/integration/mobile_auth_gateway.dart';
import 'mobile_session_sign_in_test.dart' show RecordingAppAuth;

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'form login uses Mobile gateway, rotates refresh token and logs out',
    () async {
      final paths = <String>[];
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        paths.add(request.uri.path);
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path.endsWith('/login')) {
          final body =
              jsonDecode(await utf8.decoder.bind(request).join()) as Map;
          expect(body['identifier'], '0912345678');
          expect(body['password'], 'example-password');
          request.response.write(
            jsonEncode({
              'code': 200,
              'data': {
                'accessToken': 'access-1', // carenest:allow-secret — token giả
                'refreshToken': 'refresh-1',
                'expiresAt': DateTime.now()
                    .add(const Duration(minutes: 5))
                    .toIso8601String(),
              },
            }),
          );
        } else if (request.uri.path.endsWith('/refresh')) {
          final body =
              jsonDecode(await utf8.decoder.bind(request).join()) as Map;
          expect(body['refreshToken'], 'refresh-1');
          request.response.write(
            jsonEncode({
              'code': 200,
              'data': {
                'accessToken': 'access-2', // carenest:allow-secret — token giả
                'refreshToken': 'refresh-2',
                'expiresAt': DateTime.now()
                    .add(const Duration(minutes: 5))
                    .toIso8601String(),
              },
            }),
          );
        } else if (request.uri.path.endsWith('/logout')) {
          final body =
              jsonDecode(await utf8.decoder.bind(request).join()) as Map;
          expect(body['refreshToken'], 'refresh-2');
          request.response.write(jsonEncode({'code': 200, 'data': null}));
        } else {
          request.response.write(
            jsonEncode({
              'code': 200,
              'data': {
                'userId': 7,
                'roles': ['PARENT'],
              },
            }),
          );
        }
        await request.response.close();
      });
      final auth = RecordingAppAuth();
      final session = MobileSession(
        auth: auth,
        useWebAuth: true,
        apiBaseUrl: 'http://127.0.0.1:${server.port}/api',
        issuer: 'http://127.0.0.1:${server.port}',
      );
      addTearDown(session.dispose);

      await session.signInWithPassword('0912345678', 'example-password');
      expect(session.signedIn, isTrue);
      expect(auth.authorization, isNull);
      final restored = MobileSession(
        auth: auth,
        useWebAuth: true,
        apiBaseUrl: 'http://127.0.0.1:${server.port}/api',
        issuer: '',
      );
      addTearDown(restored.dispose);
      await restored.restore();
      expect(restored.signedIn, isTrue);
      expect(await restored.accessToken(), 'access-2');
      await restored.signOut();
      expect(restored.signedIn, isFalse);
      expect(
        paths,
        containsAllInOrder([
          '/api/mobile/auth/login',
          '/api/accounts/me',
          '/api/mobile/auth/refresh',
          '/api/accounts/me',
          '/api/mobile/auth/logout',
        ]),
      );
      expect(
        await const FlutterSecureStorage().read(key: 'auth.gateway.refresh'),
        isNull,
      );
    },
  );

  test('Web-only account gets a clear App message', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      await utf8.decoder.bind(request).join();
      request.response.statusCode = 403;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({
          'code': 403,
          'errorCode': 1101,
          'desc': 'Bạn không có quyền',
          'data': null,
        }),
      );
      await request.response.close();
    });
    final gateway = HttpMobileAuthGateway(
      'http://127.0.0.1:${server.port}/api',
    );
    await expectLater(
      gateway.login('admin', 'password'),
      throwsA(
        isA<GatewayAuthException>().having(
          (error) => error.message,
          'message',
          'Tài khoản này dùng trên Web CareNest, không dùng trên App.',
        ),
      ),
    );
  });

  test('password is never sent to a non-local HTTP endpoint', () async {
    final gateway = HttpMobileAuthGateway('http://192.0.2.1/api');
    await expectLater(
      gateway.login('0912345678', 'example-password'),
      throwsA(
        isA<GatewayAuthException>().having(
          (error) => error.message,
          'message',
          'Đăng nhập cần kết nối HTTPS an toàn.',
        ),
      ),
    );
  });
}
