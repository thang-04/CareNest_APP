import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'browser_platform.dart';

class WebTokens {
  const WebTokens(this.accessToken, this.refreshToken, this.expiresAt);
  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;
}

class WebOidcException implements Exception {
  const WebOidcException(this.message, {this.invalidGrant = false});
  final String message;
  final bool invalidGrant;
  @override
  String toString() => message;
}

class WebOidcAuth {
  WebOidcAuth(this.browser, {http.Client? client})
    : _client = client ?? http.Client();

  static const clientId = 'carenest-pwa';
  static const _stateKey = 'auth.pwa.state';
  static const _verifierKey = 'auth.pwa.verifier';

  final BrowserPlatform browser;
  final http.Client _client;

  Uri get redirectUri =>
      Uri.parse('${browser.currentUri.origin}/oauth/callback');

  void begin({required String issuer, String? loginHint}) {
    final verifier = _randomUrlSafe();
    final state = _randomUrlSafe();
    browser.write(_stateKey, state);
    browser.write(_verifierKey, verifier);
    final challenge = base64UrlEncode(
      sha256.convert(utf8.encode(verifier)).bytes,
    ).replaceAll('=', '');
    final query = <String, String>{
      'response_type': 'code',
      'client_id': clientId,
      'redirect_uri': redirectUri.toString(),
      'scope': 'openid profile',
      'code_challenge': challenge,
      'code_challenge_method': 'S256',
      'state': state,
      'prompt': 'login',
      if (loginHint != null && loginHint.isNotEmpty) 'login_hint': loginHint,
    };
    browser.navigate(
      Uri.parse(
        '$issuer/protocol/openid-connect/auth',
      ).replace(queryParameters: query),
    );
  }

  Future<WebTokens?> finish({required String issuer}) async {
    final uri = browser.currentUri;
    if (uri.path != '/oauth/callback') return null;
    final state = browser.read(_stateKey);
    final verifier = browser.read(_verifierKey);
    browser.remove(_stateKey);
    browser.remove(_verifierKey);
    browser.replace(Uri.parse('${uri.origin}/login'));
    final incoming = uri.queryParameters['state'];
    final code = uri.queryParameters['code'];
    if (state == null ||
        verifier == null ||
        incoming != state ||
        code == null ||
        code.isEmpty) {
      throw StateError('Phiên đăng nhập Keycloak không hợp lệ.');
    }
    return _token(issuer, {
      'grant_type': 'authorization_code',
      'client_id': clientId,
      'redirect_uri': redirectUri.toString(),
      'code': code,
      'code_verifier': verifier,
    });
  }

  Future<WebTokens> refresh({
    required String issuer,
    required String refreshToken,
  }) => _token(issuer, {
    'grant_type': 'refresh_token',
    'client_id': clientId,
    'refresh_token': refreshToken,
  });

  Future<void> logout({
    required String issuer,
    required String refreshToken,
  }) async {
    await _client
        .post(
          Uri.parse('$issuer/protocol/openid-connect/logout'),
          body: {'client_id': clientId, 'refresh_token': refreshToken},
        )
        .timeout(const Duration(seconds: 10));
  }

  Future<WebTokens> _token(String issuer, Map<String, String> body) async {
    final response = await _client
        .post(Uri.parse('$issuer/protocol/openid-connect/token'), body: body)
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      Object? error;
      try {
        error = (jsonDecode(response.body) as Map<String, dynamic>)['error'];
      } catch (_) {
        // Keycloak có thể trả lỗi proxy không phải JSON.
      }
      throw WebOidcException(
        'Không thể xác thực với Keycloak.',
        invalidGrant: error == 'invalid_grant',
      );
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final access = data['access_token'] as String?;
    if (access == null || access.isEmpty) {
      throw const WebOidcException('Keycloak không trả access token.');
    }
    final seconds = (data['expires_in'] as num?)?.toInt() ?? 0;
    return WebTokens(
      access,
      data['refresh_token'] as String?,
      DateTime.now().add(Duration(seconds: seconds)),
    );
  }

  String _randomUrlSafe() {
    final random = Random.secure();
    final bytes = List<int>.generate(32, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }
}
