import 'dart:convert';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Session implements MobileCredentials {
  @override
  int? get userId => 7;
  @override
  int get generation => 1;
  @override
  Future<String> accessToken({bool force = false}) async =>
      force ? 'new' : 'old';
}

void main() {
  test('shared transport retries 401 with a new bearer token', () async {
    final seen = <String?>[];
    final api = MobileApi(
      _Session(),
      baseUrl: 'https://app-dev.carenest.edu.vn/api',
      client: MockClient((request) async {
        seen.add(request.headers['authorization']);
        return seen.length == 1
            ? http.Response(jsonEncode({'code': 401}), 401)
            : http.Response(
                jsonEncode({
                  'code': 200,
                  'data': {'id': 1},
                }),
                200,
              );
      }),
    );
    expect(await api.json('GET', '/me/notifications/1'), {'id': 1});
    expect(seen, ['Bearer old', 'Bearer new']);
  });

  test(
    'PUT /me/password sai mật khẩu hiện tại (1001): không gửi lại',
    () async {
      var sent = 0;
      final api = MobileApi(
        _Session(),
        baseUrl: 'https://app-dev.carenest.edu.vn/api',
        client: MockClient((request) async {
          sent++;
          return http.Response(
            jsonEncode({'code': 401, 'errorCode': 1001}),
            401,
          );
        }),
      );
      await expectLater(
        api.json('PUT', '/me/password', body: {}),
        throwsA(
          isA<ApiFailure>().having((e) => e.errorCode, 'errorCode', 1001),
        ),
      );
      expect(sent, 1);
    },
  );
}
