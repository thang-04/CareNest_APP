import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'browser_platform.dart';
import 'mobile_auth_gateway.dart';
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
    MobileAuthGateway? gateway,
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
       _client = client ?? http.Client(),
       _gateway = gateway ?? HttpMobileAuthGateway(apiBaseUrl);

  final FlutterAppAuth _auth;
  final FlutterSecureStorage _storage;
  final bool _useWebAuth;
  final WebOidcAuth? _webAuth;
  final http.Client _client;
  final MobileAuthGateway _gateway;
  final String apiBaseUrl;
  final String issuer;
  String? _access;
  String? _refresh;
  DateTime? _expires;
  Future<String>? _refreshing;
  bool _gatewayMode = false;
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
    _gatewayMode = false;
    await _storage.delete(key: 'auth.gateway.refresh');
    try {
      // App không buộc cập nhật ảnh chân dung khi đăng nhập (user chốt 13/11)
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

  /// Form App gửi thông tin đăng nhập tới gateway BE.
  Future<void> signInWithPassword(String identifier, String password) async {
    if (apiBaseUrl.isEmpty) {
      throw StateError('Chưa cấu hình địa chỉ API cho App.');
    }
    loginNotice = null;
    final generation = ++_generation;
    final tokens = await _gateway.login(identifier, password);
    if (generation != _generation) {
      await _gateway.logout(tokens.refreshToken);
      throw StateError('Phiên đăng nhập đã thay đổi.');
    }
    _gatewayMode = true;
    _access = tokens.accessToken;
    _refresh = tokens.refreshToken;
    _expires = tokens.expiresAt;
    await _storage.write(key: 'auth.gateway.refresh', value: _refresh);
    await _storage.delete(key: 'auth.refresh');
    try {
      account = await _accountRequest(_access!);
      expired = false;
      notifyListeners();
    } catch (error) {
      await signOut();
      rethrow;
    }
  }

  Future<void> setupPassword(String changeToken, String password) =>
      _gateway.setupPassword(changeToken, password);

  @override
  Future<String> accessToken({bool force = false}) async {
    if (!force &&
        _access != null &&
        _expires != null &&
        _expires!.isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
      return _access!;
    }
    _refresh ??= await _storage.read(
      key: _gatewayMode ? 'auth.gateway.refresh' : 'auth.refresh',
    );
    if (_refresh == null) throw StateError('Phiên đăng nhập đã hết hạn.');
    return _refreshing ??= (_gatewayMode ? _renewGateway() : _renew())
        .whenComplete(() => _refreshing = null);
  }

  Future<String> _renewGateway() async {
    final generation = _generation;
    final refresh = _refresh!;
    GatewayTokens tokens;
    try {
      tokens = await _gateway.refresh(refresh);
    } on GatewayAuthException catch (error) {
      if (error.status == 401 && generation == _generation) {
        expired = true;
        await clear();
      }
      rethrow;
    }
    if (generation != _generation) {
      await _gateway.logout(tokens.refreshToken);
      throw StateError('Phiên đăng nhập đã thay đổi.');
    }
    _access = tokens.accessToken;
    _refresh = tokens.refreshToken;
    _expires = tokens.expiresAt;
    await _storage.write(key: 'auth.gateway.refresh', value: _refresh);
    return _access!;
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
    if (apiBaseUrl.isEmpty) {
      return;
    }
    if (_useWebAuth && issuer.isNotEmpty) {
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
    final gatewayRefresh = await _storage.read(key: 'auth.gateway.refresh');
    _gatewayMode = gatewayRefresh != null;
    if (_gatewayMode) {
      _refresh = gatewayRefresh;
    } else if (issuer.isEmpty ||
        await _storage.read(key: 'auth.refresh') == null) {
      return;
    }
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

  /// Đổi mật khẩu xong: BE và Keycloak đã thu hồi mọi phiên ⇒ chỉ xóa phiên trên máy, về Đăng nhập kèm lời báo.
  Future<void> endAfterPasswordChange() async {
    expired = false;
    loginNotice = 'Mật khẩu mới đã được lưu. Vui lòng đăng nhập lại.';
    await clear();
  }

  Future<void> clear() async {
    _generation++;
    _access = null;
    _refresh = null;
    _expires = null;
    account = null;
    await _storage.delete(key: 'auth.refresh');
    await _storage.delete(key: 'auth.gateway.refresh');
    _gatewayMode = false;
    notifyListeners();
  }

  Future<void> signOut() async {
    expired = false;
    loginNotice = null;
    if (_gatewayMode) {
      final refresh =
          _refresh ?? await _storage.read(key: 'auth.gateway.refresh');
      if (refresh != null) {
        try {
          await _gateway.logout(refresh);
        } catch (_) {
          // Ngoại tuyến vẫn xóa phiên cục bộ trên máy dùng chung.
        }
      }
      await clear();
      return;
    }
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
