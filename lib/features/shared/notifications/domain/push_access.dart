/// Trình duyệt cho PWA nhận thông báo đẩy tới đâu.
enum PushAccess {
  granted,

  /// Chưa hỏi, hoặc người dùng đã đóng hộp xin quyền.
  askable,
  blocked,

  /// iPhone, iPad: chỉ nhận được khi mở từ biểu tượng ở Màn hình chính.
  needsInstall,
  unsupported,
}

PushAccess resolvePushAccess({
  required bool supported,
  required String permission,
  required String userAgent,
  required int maxTouchPoints,
  required bool installed,
}) {
  if (supported) {
    return switch (permission) {
      'granted' => PushAccess.granted,
      'denied' => PushAccess.blocked,
      _ => PushAccess.askable,
    };
  }
  // iPad tự khai là máy Mac, chỉ khác ở màn cảm ứng
  final apple =
      RegExp('iPhone|iPad|iPod').hasMatch(userAgent) ||
      (userAgent.contains('Macintosh') && maxTouchPoints > 1);
  return apple && !installed ? PushAccess.needsInstall : PushAccess.unsupported;
}
