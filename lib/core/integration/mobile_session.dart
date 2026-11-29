import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'browser_platform.dart';
import 'mobile_api.dart';
import 'mobile_config.dart';
import 'web_oidc_auth.dart';

abstract interface class MobileCredentials {
  int? get userId;
  int get generation;
  Future<String> accessToken({bool force = false});
}

class MobileSession extends ChangeNotifier implements MobileCredentials {
  MobileSession({
    FlutterAppAuth? auth,
    FlutterSecureStorage? storage,
    WebOidcAuth? webAuth,
    bool? useWebAuth,
    http.Client? client,
    this.apiBaseUrl = MobileConfig.apiBaseUrl,
    this.issuer = MobileConfig.issuer,
  }) : _auth = auth ?? const FlutterAppAuth(),
       _storage = storage ?? const FlutterSecureStorage(),
       _useWebAuth = useWebAuth ?? kIsWeb,
       _webAuth =
           webAuth ?? (kIsWeb ? WebOidcAuth(createBrowserPlatform()) : null),
       _client = client ?? http.Client();

  final FlutterAppAuth _auth;
  final FlutterSecureStorage _storage;
  final bool _useWebAuth;
  final WebOidcAuth? _webAuth;
  final http.Client _client;
  final String apiBaseUrl;
  final String issuer;
  String? _access;
  String? _refresh;
  DateTime? _expires;
  Future<String>? _refreshing;
  Map<String, dynamic>? account;
  int _generation = 0;
  @override
  int get generation => _generation;
  bool get signedIn => account != null && _access != null;
  @override
  int? get userId => account?['userId'] as int?;

  /// Phiên bị Keycloak kết thúc khi đang dùng; màn Đăng nhập báo lý do. Về false khi đăng nhập hoặc đăng xuất.
  bool expired = false;
  String? loginNotice;

  /// `loginHint`: mở trang Keycloak có sẵn tên đăng nhập (sau kích hoạt tài khoản, AUTH-18).
  Future<void> signIn({String? loginHint}) async {
    loginNotice = null;
    if (apiBaseUrl.isEmpty || issuer.isEmpty) {
      throw StateError('Chưa cấu hình địa chỉ API và Keycloak cho App.');
    }
    if (_useWebAuth) {
      _webAuth!.begin(issuer: issuer, loginHint: loginHint);
      // Trình duyệt chuyển hẳn sang Keycloak; callback được xử lý ở restore().
      await Completer<void>().future;
      return;
    }
    final generation = ++_generation;
    final result = await _auth.authorizeAndExchangeCode(
      AuthorizationTokenRequest(
        MobileConfig.clientId,
        MobileConfig.redirectUri,
        issuer: issuer,
        scopes: ['openid', 'profile'],
        loginHint: loginHint,
        // Máy dùng chung (AUTH-22): luôn hỏi mật khẩu, không vào bằng phiên cũ của trình duyệt
        promptValues: const ['login'],
        // Chỉ bản debug cho Keycloak local qua http; release vẫn bắt buộc https.
        allowInsecureConnections: kDebugMode,
      ),
    );
    if (generation != _generation) {
      throw StateError('Phiên đăng nhập đã thay đổi.');
    }
    _access = result.accessToken;
    _refresh = result.refreshToken;
    _expires = result.accessTokenExpirationDateTime;
    if (_access == null || _refresh == null) {
      throw StateError('Phiên đăng nhập không đầy đủ.');
    }
    await _storage.write(key: 'auth.refresh', value: _refresh);
    try {
      // App không buộc cập nhật ảnh chân dung khi đăng nhập (user chốt 13/11) ⇒ bỏ qua `profileUpdateRequired`
      account = await _accountRequest(_access!);
      expired = false;
      notifyListeners();
    } catch (error) {
      // Bị BE từ chối ⇒ thu hồi phiên ở Keycloak luôn, người sau không vào lại được bằng phiên này
      if (error is ApiFailure && error.status == 403) {
        await signOut();
      } else {
        await clear();
      }
      rethrow;
    }
  }

  @override
  Future<String> accessToken({bool force = false}) async {
    if (!force &&
        _access != null &&
        _expires != null &&
        _expires!.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return _access!;
    }
    _refresh ??= await _storage.read(key: 'auth.refresh');
    if (_refresh == null) throw StateError('Phiên đăng nhập đã hết hạn.');
    return _refreshing ??= _renew().whenComplete(() => _refreshing = null);
  }

  Future<String> _renew() async {
    final generation = _generation;
    if (_useWebAuth) {
      final WebTokens result;
      try {
        result = await _webAuth!.refresh(
          issuer: issuer,
          refreshToken: _refresh!,
        );
      } on WebOidcException catch (error) {
        if (error.invalidGrant && generation == _generation) {
          expired = true;
          await clear();
        }
        rethrow;
      }
      if (generation != _generation) {
        throw StateError('Phiên đăng nhập đã thay đổi.');
      }
      _access = result.accessToken;
      _refresh = result.refreshToken ?? _refresh;
      _expires = result.expiresAt;
      await _storage.write(key: 'auth.refresh', value: _refresh);
      return _access!;
    }
    final TokenResponse result;
    try {
      result = await _auth.token(
        TokenRequest(
          MobileConfig.clientId,
          MobileConfig.redirectUri,
          issuer: issuer,
          refreshToken: _refresh,
          allowInsecureConnections: kDebugMode,
        ),
      );
    } on FlutterAppAuthPlatformException catch (error) {
      // Keycloak từ chối refresh token (hết phiên 30 phút / 10 giờ) ⇒ về Đăng nhập (Q10); lỗi mạng giữ phiên
      if (error.platformErrorDetails.error ==
              FlutterAppAuthOAuthError.invalidGrant &&
          generation == _generation) {
        expired = true;
        await clear();
      }
      rethrow;
    }
    if (generation != _generation || result.accessToken == null) {
      throw StateError('Phiên đăng nhập đã thay đổi.');
    }
    _access = result.accessToken;
    _refresh = result.refreshToken ?? _refresh;
    _expires = result.accessTokenExpirationDateTime;
    await _storage.write(key: 'auth.refresh', value: _refresh);
    return _access!;
  }

  Future<void> restore() async {
    if (apiBaseUrl.isEmpty || issuer.isEmpty) {
      return;
    }
    if (_useWebAuth) {
      try {
        final result = await _webAuth!.finish(issuer: issuer);
        if (result != null) {
          _access = result.accessToken;
          _refresh = result.refreshToken;
          _expires = result.expiresAt;
          if (_refresh == null) {
            throw StateError('Phiên đăng nhập không đầy đủ.');
          }
          await _storage.write(key: 'auth.refresh', value: _refresh);
          account = await _accountRequest(_access!);
          expired = false;
          loginNotice = null;
          notifyListeners();
          return;
        }
      } catch (error) {
        if (error is ApiFailure && error.status == 403) {
          await signOut();
        } else {
          await clear();
        }
        loginNotice = error is ApiFailure
            ? error.message
            : 'Không thể hoàn tất đăng nhập. Vui lòng thử lại.';
        expired = false;
        notifyListeners();
        return;
      }
    }
    if (await _storage.read(key: 'auth.refresh') == null) return;
    try {
      final token = await accessToken();
      account = await _accountRequest(token);
      notifyListeners();
    } catch (_) {
      _access = null;
      account = null;
    }
  }

  Future<Map<String, dynamic>> _accountRequest(String token) async {
    final response = await _client
        .get(
          Uri.parse('$apiBaseUrl/accounts/me'),
          headers: {'Authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode != 200) {
      final code = body['errorCode'];
      // 1101: token App của BGH/Admin (ADR-0022); 1014: tài khoản chưa được cấp quyền
      throw ApiFailure(response.statusCode, switch (code) {
        1101 => 'Tài khoản này dùng trên Web CareNest, không dùng trên App.',
        1014 => 'Tài khoản chưa dùng được. Vui lòng liên hệ nhà trường.',
        _ => 'Không thể xác minh tài khoản (${response.statusCode}).',
      }, code);
    }
    return body['data'] as Map<String, dynamic>;
  }

  Future<void> clear() async {
    _generation++;
    _access = null;
    _refresh = null;
    _expires = null;
    account = null;
    await _storage.delete(key: 'auth.refresh');
    notifyListeners();
  }

  Future<void> signOut() async {
    expired = false;
    loginNotice = null;
    final refresh = _refresh ?? await _storage.read(key: 'auth.refresh');
    if (refresh != null && issuer.isNotEmpty) {
      try {
        if (_useWebAuth) {
          await _webAuth!.logout(issuer: issuer, refreshToken: refresh);
        } else {
          await _client
              .post(
                Uri.parse('$issuer/protocol/openid-connect/logout'),
                body: {
                  'client_id': MobileConfig.clientId,
                  'refresh_token': refresh,
                },
              )
              .timeout(const Duration(seconds: 10));
        }
      } catch (_) {
        /* Vẫn xóa phiên cục bộ khi ngoại tuyến. */
      }
    }
    await clear();
  }
}
