import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';

class _Session implements MobileCredentials {
  @override
  int? get userId => 4;
  @override
  int get generation => 0;
  @override
  Future<String> accessToken({bool force = false}) async => 'fake';
}

void main() {
  test('changePassword_wrongCurrent_sendsOnce', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final bodies = <Object?>[];
    server.listen((request) async {
      expect('${request.method} ${request.uri.path}', 'PUT /api/me/password');
      bodies.add(jsonDecode(await utf8.decoder.bind(request).join()));
      request.response
        ..statusCode = 401
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({'code': 401, 'errorCode': 1001, 'desc': 'x'}));
      await request.response.close();
    });
    final api = MobileApi(
      _Session(),
      baseUrl: 'http://127.0.0.1:${server.port}/api',
    );

    await expectLater(
      api.changePassword('cu-gia-1', 'moi-gia-1'),
      throwsA(isA<ApiFailure>().having((e) => e.errorCode, 'errorCode', 1001)),
    );
    // Không gửi lại: mỗi lần sai tính vào giới hạn khóa của Keycloak
    expect(bodies, [
      {
        'currentPassword': 'cu-gia-1', // carenest:allow-secret — dữ liệu giả
        'newPassword': 'moi-gia-1', // carenest:allow-secret — dữ liệu giả
        'confirmPassword': 'moi-gia-1', // carenest:allow-secret — dữ liệu giả
      },
    ]);
  });
}
