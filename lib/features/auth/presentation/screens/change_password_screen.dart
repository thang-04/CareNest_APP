import 'package:flutter/material.dart';

import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/auth/data/change_password_api.dart';
import 'package:carenest_app/features/auth/presentation/screens/new_password_screen.dart';

/// Tự đổi mật khẩu từ Tài khoản, phiên thật (user chốt 18/12, thay "Yêu cầu cấp lại mật khẩu").
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({
    super.key,
    required this.api,
    required this.onChanged,
    this.sharedAccount = false,
  });

  final ChangePasswordGateway api;

  /// Phiên cũ đã bị BE hủy ⇒ xóa phiên trên máy, về Đăng nhập.
  final Future<void> Function() onChanged;

  /// Tài khoản bếp dùng chung cả tổ (AUTH-22).
  final bool sharedAccount;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  bool _busy = false;
  String? _error;

  Future<void> _save(String? current, String next) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.change(current!, next);
      await widget.onChanged();
      return;
    } on ApiFailure catch (error) {
      _error = switch (error.errorCode) {
        1001 => 'Mật khẩu hiện tại không đúng.',
        1009 => 'Mật khẩu chưa đạt yêu cầu. Vui lòng chọn mật khẩu khác.',
        1021 => 'Mật khẩu mới không được trùng tên đăng nhập.',
        _ when error.status >= 500 =>
          'Chưa đổi được mật khẩu. Vui lòng thử lại sau.',
        _ => loadFailureMessage(error),
      };
    } on Exception {
      // Mất mạng giữa chừng: BE có thể đã đổi xong
      _error =
          'Chưa xác nhận được kết quả. Kiểm tra mạng rồi thử lại. '
          'Nếu mật khẩu hiện tại bị báo sai, hãy đăng xuất và đăng nhập bằng mật khẩu mới.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: NewPasswordScreen(
        requireCurrent: true,
        // Cùng luật BE với khôi phục mật khẩu: 8–128 ký tự
        recovery: true,
        notice: widget.sharedAccount
            ? 'Tài khoản bếp dùng chung cho cả tổ. Đổi xong, mọi người phải đăng nhập lại bằng mật khẩu mới.'
            : 'Đổi xong, bạn cần đăng nhập lại bằng mật khẩu mới trên mọi thiết bị.',
        busy: _busy,
        error: _error,
        onSave: _save,
      ),
    );
  }
}
