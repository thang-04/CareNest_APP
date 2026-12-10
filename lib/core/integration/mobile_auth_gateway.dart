import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class GatewayAuthException implements Exception {
  GatewayAuthException(this.status, this.message, [this.errorCode, this.data]);
  final int status;
  final String message;
  final Object? errorCode;
  final Map<String, dynamic>? data;
  @override
  String toString() => message;
}

class PasswordSetupRequired implements Exception {
  PasswordSetupRequired(this.changeToken, this.expiresAt);
  final String changeToken;
  final DateTime expiresAt;
  @override
  String toString() => 'Bạn cần đặt mật khẩu mới trước khi đăng nhập.';
}

class GatewayTokens {
  const GatewayTokens(this.accessToken, this.refreshToken, this.expiresAt);
  final String accessToken;
  final String refreshToken;
  final DateTime expiresAt;

  factory GatewayTokens.fromJson(Map<String, dynamic> json) {
    final access = json['accessToken'];
    final refresh = json['refreshToken'];
    final expiry = json['expiresAt'];
    if (access is! String ||
        access.isEmpty ||
        refresh is! String ||
        refresh.isEmpty ||
        expiry is! String) {
      throw GatewayAuthException(
        0,
        'Phản hồi đăng nhập không hợp lệ. Vui lòng thử lại.',
      );
    }
    try {
      return GatewayTokens(access, refresh, DateTime.parse(expiry));
    } on FormatException {
      throw GatewayAuthException(
        0,
        'Phản hồi đăng nhập không hợp lệ. Vui lòng thử lại.',
      );
    }
  }
}

abstract interface class MobileAuthGateway {
  Future<GatewayTokens> login(String identifier, String password);
  Future<GatewayTokens> refresh(String refreshToken);
  Future<void> logout(String refreshToken);
  Future<void> setupPassword(String changeToken, String password);
}

class HttpMobileAuthGateway implements MobileAuthGateway {
  HttpMobileAuthGateway(this.apiBaseUrl);
  final String apiBaseUrl;

  @override
  Future<GatewayTokens> login(String identifier, String password) async {
    try {
      final data = await _post('/mobile/auth/login', {
        'identifier': identifier,
        'password': password, // carenest:allow-secret — trường request
      });
      return GatewayTokens.fromJson(data);
    } on GatewayAuthException catch (error) {
      if (error.status == 428 && error.data != null) {
        final token = error.data!['changeToken'];
        final expiry = error.data!['expiresAt'];
        if (token is String && expiry is String) {
          throw PasswordSetupRequired(token, DateTime.parse(expiry));
        }
      }
      rethrow;
    }
  }

  @override
  Future<GatewayTokens> refresh(String refreshToken) async =>
      GatewayTokens.fromJson(
        await _post('/mobile/auth/refresh', {'refreshToken': refreshToken}),
      );

  @override
  Future<void> logout(String refreshToken) async {
    await _post('/mobile/auth/logout', {'refreshToken': refreshToken});
  }

  @override
  Future<void> setupPassword(String changeToken, String password) async {
    await _post('/mobile/auth/password/setup', {
      'changeToken': changeToken,
      'newPassword': password, // carenest:allow-secret — trường request
      'confirmPassword': password, // carenest:allow-secret — trường request
    });
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, String> body,
  ) async {
    final uri = Uri.parse('$apiBaseUrl$path');
    final localDebug =
        kDebugMode &&
        uri.scheme == 'http' &&
        {'localhost', '127.0.0.1', '::1'}.contains(uri.host);
    if (uri.scheme != 'https' && !localDebug) {
      throw GatewayAuthException(0, 'Đăng nhập cần kết nối HTTPS an toàn.');
    }
    final client = http.Client();
    try {
      final response = await client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 15));
      final envelope = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode >= 400) {
        final message =
            response.statusCode == 403 && envelope['errorCode'] == 1101
            ? 'Tài khoản này dùng trên Web CareNest, không dùng trên App.'
            : envelope['desc'] as String? ?? 'Không thể đăng nhập.';
        throw GatewayAuthException(
          response.statusCode,
          message,
          envelope['errorCode'],
          envelope['data'] is Map<String, dynamic>
              ? envelope['data'] as Map<String, dynamic>
              : null,
        );
      }
      return envelope['data'] is Map<String, dynamic>
          ? envelope['data'] as Map<String, dynamic>
          : <String, dynamic>{};
    } on http.ClientException {
      throw GatewayAuthException(
        0,
        'Không kết nối được máy chủ. Vui lòng thử lại.',
      );
    } on TimeoutException {
      throw GatewayAuthException(0, 'Kết nối quá thời gian. Vui lòng thử lại.');
    } on FormatException {
      throw GatewayAuthException(
        0,
        'Phản hồi máy chủ không hợp lệ. Vui lòng thử lại.',
      );
    } finally {
      client.close();
    }
  }
}
