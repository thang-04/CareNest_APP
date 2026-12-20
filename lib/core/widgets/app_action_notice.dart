import 'package:flutter/material.dart';

/// Thanh báo ngắn có nút, tự tắt sau 6 giây. Cái mới thay cái cũ, không xếp hàng.
void showAppActionNotice(
  ScaffoldMessengerState messenger, {
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
}) {
  messenger
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 6),
        // SnackBar có nút mặc định không tự tắt
        persist: false,
        action: SnackBarAction(label: actionLabel, onPressed: onAction),
      ),
    );
}
