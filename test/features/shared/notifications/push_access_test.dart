import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/features/shared/notifications/data/web_push_config.dart';
import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';

const _iphone =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_5 like Mac OS X) AppleWebKit/605.1.15';
const _ipad =
    'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15';
const _android = 'Mozilla/5.0 (Linux; Android 16) Chrome/143.0.0.0 Mobile';

PushAccess _resolve({
  bool supported = true,
  String permission = 'default',
  String userAgent = _android,
  int maxTouchPoints = 5,
  bool installed = false,
}) => resolvePushAccess(
  supported: supported,
  permission: permission,
  userAgent: userAgent,
  maxTouchPoints: maxTouchPoints,
  installed: installed,
);

void main() {
  test('quyền của trình duyệt quyết định khi có hỗ trợ', () {
    expect(_resolve(), PushAccess.askable);
    expect(_resolve(permission: 'granted'), PushAccess.granted);
    expect(_resolve(permission: 'denied'), PushAccess.blocked);
    expect(_resolve(userAgent: _iphone, installed: true), PushAccess.askable);
  });

  test('iPhone, iPad mở trong tab ⇒ cần thêm vào Màn hình chính', () {
    for (final userAgent in [_iphone, _ipad]) {
      expect(
        _resolve(supported: false, userAgent: userAgent),
        PushAccess.needsInstall,
      );
    }
  });

  test('không hỗ trợ thật sự thì không bảo cài lại', () {
    expect(
      _resolve(supported: false, userAgent: _iphone, installed: true),
      PushAccess.unsupported,
    );
    expect(_resolve(supported: false), PushAccess.unsupported);
    // Máy Mac không có màn cảm ứng
    expect(
      _resolve(supported: false, userAgent: _ipad, maxTouchPoints: 0),
      PushAccess.unsupported,
    );
  });

  test('service worker dùng cùng cấu hình Firebase với App', () {
    final worker = File('web/firebase-messaging-sw.js').readAsStringSync();
    final options = WebPushConfig.options;
    for (final value in [
      options.apiKey,
      options.appId,
      options.messagingSenderId,
      options.projectId,
    ]) {
      expect(worker, contains("'$value'"));
    }
  });
}
