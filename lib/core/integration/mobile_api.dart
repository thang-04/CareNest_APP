import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'mobile_config.dart';
import 'mobile_dev_clock.dart';
import 'mobile_session.dart';

class ApiFailure implements Exception {
  ApiFailure(this.status, this.message, [this.errorCode]);
  final int status;
  final String message;
  final Object? errorCode;
  @override
  String toString() => message;
}

class MobileApi {
  MobileApi(
    this.session, {
    this.baseUrl = MobileConfig.apiBaseUrl,
    this.devClock,
    http.Client? client,
  }) : _client = client ?? http.Client();
  final MobileCredentials session;
  final String baseUrl;
  final MobileDevClock? devClock;
  final http.Client _client;

  /// Đổi mật khẩu của chính mình (`PUT /me/password`). 401 ở đây là sai mật khẩu hiện tại ⇒ không gửi lại.
  Future<void> changePassword(String current, String next) async {
    await _request(
      'PUT',
      '/me/password',
      body: {
        'currentPassword': current, // carenest:allow-secret — trường request
        'newPassword': next, // carenest:allow-secret — trường request
        'confirmPassword': next, // carenest:allow-secret — trường request
      },
      retryUnauthorized: false,
    );
  }

  Future<Object?> json(String method, String path, {Object? body}) async {
    final bytes = await _request(method, path, body: body);
    final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    return decoded['data'];
  }

  Future<Uint8List> binary(String path) => _request('GET', path);

  /// API công khai (vd. `POST /parent-activation`, AUTH-18): không gửi Bearer, không cần phiên.
  Future<Object?> publicJson(String method, String path, {Object? body}) async {
    final bytes = await _request(method, path, body: body, auth: false);
    final decoded = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    return decoded['data'];
  }

  /// Gửi một tệp dạng `multipart/form-data` (vd. ảnh chân dung, ảnh bữa); Bearer và refresh như [json].
  Future<Object?> multipart(
    String method,
    String path, {
    required String field,
    required Uint8List bytes,
    required String filename,
    required String contentType,
  }) async {
    final boundary = 'carenest-${DateTime.now().microsecondsSinceEpoch}';
    final head = utf8.encode(
      '--$boundary\r\n'
      'Content-Disposition: form-data; name="$field"; filename="$filename"\r\n'
      'Content-Type: $contentType\r\n\r\n',
    );
    final tail = utf8.encode('\r\n--$boundary--\r\n');
    final raw = await _request(
      method,
      path,
      form: (
        type: 'multipart/form-data; boundary=$boundary',
        bytes: Uint8List.fromList([...head, ...bytes, ...tail]),
      ),
    );
    final decoded = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    return decoded['data'];
  }

  Future<Uint8List> _request(
    String method,
    String path, {
    Object? body,
    bool auth = true,
    bool retryUnauthorized = true,
    ({String type, Uint8List bytes})? form,
  }) async {
    final owner = session.userId;
    final generation = session.generation;
    final uri = Uri.parse('$baseUrl$path');
    final simulated = auth && MobileDevClock.supports(uri)
        ? devClock?.requestTime
        : null;
    if (auth && owner == null) {
      throw ApiFailure(401, 'Bạn cần đăng nhập.');
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      final token = auth
          ? await session.accessToken(force: attempt == 1)
          : null;
      if (session.userId != owner || session.generation != generation) {
        throw ApiFailure(401, 'Phiên đăng nhập đã thay đổi.');
      }
      final request = http.Request(method, uri);
      if (simulated != null) {
        request.headers[MobileDevClock.headerName] = simulated;
      }
      if (token != null) request.headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      } else if (form != null) {
        request.headers['Content-Type'] = form.type;
        request.bodyBytes = form.bytes;
      }
      final response = await _client
          .send(request)
          .timeout(const Duration(seconds: 15));
      final bytes = await response.stream.toBytes().timeout(
        const Duration(seconds: 15),
      );
      if (auth &&
          (session.userId != owner || session.generation != generation)) {
        throw ApiFailure(401, 'Phiên đăng nhập đã thay đổi.');
      }
      if (auth &&
          retryUnauthorized &&
          response.statusCode == 401 &&
          attempt == 0) {
        continue;
      }
      if (response.statusCode >= 400) {
        Map<String, dynamic> error = {};
        try {
          error = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        } catch (_) {
          /* Lỗi không phải JSON. */
        }
        throw ApiFailure(
          response.statusCode,
          error['desc'] as String? ?? 'Không thể tải dữ liệu.',
          error['errorCode'],
        );
      }
      return bytes;
    }
    throw ApiFailure(401, 'Phiên đăng nhập đã hết hạn.');
  }

  Future<void> registerDevice(String token) async =>
      json('PUT', '/me/devices', body: {'token': token, 'platform': 'ANDROID'});
  Future<void> unregisterDevice(String token) async => json(
    'DELETE',
    '/me/devices',
    body: {'token': token, 'platform': 'ANDROID'},
  );
}
