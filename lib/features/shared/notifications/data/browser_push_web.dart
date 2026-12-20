import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:web/web.dart' as web;

import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';
import 'browser_push.dart';

BrowserPush createBrowserPush() => _WebPush();

extension type _AppleNavigator(JSObject _) implements JSObject {
  external JSBoolean? get standalone;
}

extension type _OpenMessage(JSObject _) implements JSObject {
  external JSAny? get type;
  external JSAny? get id;
}

class _WebPush implements BrowserPush {
  web.Navigator get _navigator => web.window.navigator;

  bool get _supported =>
      globalContext.has('Notification') &&
      globalContext.has('PushManager') &&
      _navigator.has('serviceWorker');

  @override
  PushAccess access() => resolvePushAccess(
    supported: _supported,
    permission: _supported ? web.Notification.permission : 'default',
    userAgent: _navigator.userAgent,
    maxTouchPoints: _navigator.maxTouchPoints,
    installed:
        (_AppleNavigator(_navigator).standalone?.toDart ?? false) ||
        web.window.matchMedia('(display-mode: standalone)').matches,
  );

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    final result = await web.Notification.requestPermission().toDart;
    return result.toDart == 'granted';
  }

  @override
  int? takeInitialNotification() {
    final uri = Uri.base;
    final value = uri.queryParameters['notification'];
    if (value == null) return null;
    final query = {...uri.queryParameters}..remove('notification');
    web.window.history.replaceState(
      web.window.history.state,
      '',
      Uri(
        path: uri.path,
        queryParameters: query.isEmpty ? null : query,
        fragment: uri.hasFragment ? uri.fragment : null,
      ).toString(),
    );
    return int.tryParse(value);
  }

  // Service worker gửi sang khi người dùng chạm thông báo mà App còn mở
  @override
  late final Stream<int> opened = () {
    final controller = StreamController<int>.broadcast();
    if (_navigator.has('serviceWorker')) {
      _navigator.serviceWorker.addEventListener(
        'message',
        (web.MessageEvent event) {
          final data = event.data;
          if (data == null || !data.isA<JSObject>()) return;
          final message = _OpenMessage(data as JSObject);
          if (message.type.dartify() != 'carenest-open-notification') return;
          final id = message.id.dartify();
          if (id is num) controller.add(id.toInt());
        }.toJS,
      );
    }
    return controller.stream;
  }();
}
