import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';
import 'browser_push_stub.dart'
    if (dart.library.js_interop) 'browser_push_web.dart'
    as platform;

/// Phần thông báo đẩy do trình duyệt giữ: quyền và việc mở App từ thông báo.
abstract interface class BrowserPush {
  PushAccess access();
  Future<bool> requestPermission();

  /// Thông báo đã mở App; chỉ trả về một lần, tải lại trang không mở lại.
  int? takeInitialNotification();
  Stream<int> get opened;
}

BrowserPush createBrowserPush() => platform.createBrowserPush();
