import 'dart:convert';

import 'package:carenest_app/core/integration/browser_platform.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:carenest_app/core/integration/web_oidc_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Browser implements BrowserPlatform {
  @override
  Uri currentUri = Uri.parse('https://app-dev.carenest.edu.vn/login');
  final values = <String, String>{};
  Uri? navigated;
  @override
  String? read(String key) => values[key];
  @override
  void write(String key, String value) => values[key] = value;
  @override
  void remove(String key) => values.remove(key);
  @override
  void navigate(Uri url) => navigated = url;
  @override
  void replace(Uri url) {}
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('web callback restores an account using the exchanged token', () async {
    final browser = _Browser();
    final client = MockClient((request) async {
      if (request.url.path.endsWith('/token')) {
        return http.Response(
          jsonEncode({
            'access_token': 'access',
            'refresh_token': 'refresh',
            'expires_in': 300,
          }),
          200,
        );
      }
      expect(request.headers['authorization'], 'Bearer access');
      return http.Response(
        jsonEncode({
          'code': 200,
          'data': {
            'userId': 7,
            'roles': ['PARENT'],
          },
        }),
        200,
      );
    });
    final webAuth = WebOidcAuth(browser, client: client);
    webAuth.begin(issuer: 'https://auth-dev.carenest.edu.vn/realms/carenest');
    final state = browser.navigated!.queryParameters['state'];
    browser.currentUri = Uri.parse(
      'https://app-dev.carenest.edu.vn/oauth/callback?code=abc&state=$state',
    );
    final session = MobileSession(
      useWebAuth: true,
      webAuth: webAuth,
      client: client,
      apiBaseUrl: 'https://app-dev.carenest.edu.vn/api',
      issuer: 'https://auth-dev.carenest.edu.vn/realms/carenest',
    );
    addTearDown(session.dispose);
    await session.restore();
    expect(session.signedIn, isTrue);
    expect(session.userId, 7);
    expect(
      await const FlutterSecureStorage().read(key: 'auth.refresh'),
      'refresh',
    );
  });

  test(
    'web callback revokes a token rejected by the App role contract',
    () async {
      final browser = _Browser();
      var logoutCalls = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/token')) {
          return http.Response(
            jsonEncode({
              'access_token': 'access',
              'refresh_token': 'refresh',
              'expires_in': 300,
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/logout')) {
          logoutCalls++;
          return http.Response('', 204);
        }
        return http.Response(jsonEncode({'code': 403, 'errorCode': 1101}), 403);
      });
      final webAuth = WebOidcAuth(browser, client: client);
      webAuth.begin(issuer: 'https://auth-dev.carenest.edu.vn/realms/carenest');
      final state = browser.navigated!.queryParameters['state'];
      browser.currentUri = Uri.parse(
        'https://app-dev.carenest.edu.vn/oauth/callback?code=abc&state=$state',
      );
      final session = MobileSession(
        useWebAuth: true,
        webAuth: webAuth,
        client: client,
        apiBaseUrl: 'https://app-dev.carenest.edu.vn/api',
        issuer: 'https://auth-dev.carenest.edu.vn/realms/carenest',
      );
      addTearDown(session.dispose);
      await session.restore();
      expect(session.signedIn, isFalse);
      expect(logoutCalls, 1);
      expect(
        session.loginNotice,
        'Tài khoản này dùng trên Web CareNest, không dùng trên App.',
      );
      expect(
        await const FlutterSecureStorage().read(key: 'auth.refresh'),
        isNull,
      );
    },
  );
}
