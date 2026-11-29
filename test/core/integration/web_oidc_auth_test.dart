import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:carenest_app/core/integration/browser_platform.dart';
import 'package:carenest_app/core/integration/web_oidc_auth.dart';

class _Browser implements BrowserPlatform {
  @override
  Uri currentUri = Uri.parse('https://app-dev.carenest.edu.vn/login');
  final values = <String, String>{};
  Uri? navigated;
  Uri? replaced;
  @override
  String? read(String key) => values[key];
  @override
  void write(String key, String value) => values[key] = value;
  @override
  void remove(String key) => values.remove(key);
  @override
  void navigate(Uri url) => navigated = url;
  @override
  void replace(Uri url) => replaced = url;
}

void main() {
  const issuer = 'https://auth-dev.carenest.edu.vn/realms/carenest';

  test('login uses a separate public client, S256 PKCE and exact callback', () {
    final browser = _Browser();
    final auth = WebOidcAuth(browser);
    auth.begin(issuer: issuer, loginHint: 'parent.demo');
    final query = browser.navigated!.queryParameters;
    expect(
      browser.navigated!.path,
      '/realms/carenest/protocol/openid-connect/auth',
    );
    expect(query['client_id'], 'carenest-pwa');
    expect(
      query['redirect_uri'],
      'https://app-dev.carenest.edu.vn/oauth/callback',
    );
    expect(query['code_challenge_method'], 'S256');
    expect(query['code_challenge'], isNotEmpty);
    expect(query['state'], isNotEmpty);
    expect(query['prompt'], 'login');
    expect(query['login_hint'], 'parent.demo');
  });

  test('callback rejects a mismatched state without exchanging code', () async {
    final browser = _Browser();
    final auth = WebOidcAuth(
      browser,
      client: MockClient((_) async => fail('token endpoint called')),
    );
    auth.begin(issuer: issuer);
    browser.currentUri = Uri.parse(
      'https://app-dev.carenest.edu.vn/oauth/callback?code=abc&state=wrong',
    );
    await expectLater(auth.finish(issuer: issuer), throwsStateError);
    expect(
      browser.replaced,
      Uri.parse('https://app-dev.carenest.edu.vn/login'),
    );
  });

  test('callback exchanges code with verifier and removes URL query', () async {
    final browser = _Browser();
    http.Request? sent;
    final auth = WebOidcAuth(
      browser,
      client: MockClient((request) async {
        sent = request;
        return http.Response(
          jsonEncode({
            'access_token': 'access',
            'refresh_token': 'refresh',
            'expires_in': 300,
          }),
          200,
        );
      }),
    );
    auth.begin(issuer: issuer);
    final state = browser.navigated!.queryParameters['state'];
    browser.currentUri = Uri.parse(
      'https://app-dev.carenest.edu.vn/oauth/callback?code=abc&state=$state',
    );
    final tokens = await auth.finish(issuer: issuer);
    expect(tokens!.accessToken, 'access');
    expect(tokens.refreshToken, 'refresh');
    final request = sent!;
    expect(request.url.path, '/realms/carenest/protocol/openid-connect/token');
    expect(request.bodyFields['code_verifier'], isNotEmpty);
    expect(request.bodyFields['client_id'], 'carenest-pwa');
    expect(
      request.bodyFields['redirect_uri'],
      'https://app-dev.carenest.edu.vn/oauth/callback',
    );
    expect(
      browser.replaced,
      Uri.parse('https://app-dev.carenest.edu.vn/login'),
    );
    expect(browser.values, isEmpty);
  });
}
