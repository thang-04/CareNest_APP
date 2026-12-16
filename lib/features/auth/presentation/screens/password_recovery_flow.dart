import 'package:flutter/material.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/auth/data/password_recovery_api.dart';

import 'forgot_password_screen.dart';
import 'new_password_screen.dart';
import 'otp_verify_screen.dart';

class PasswordRecoveryFlow extends StatefulWidget {
  const PasswordRecoveryFlow({
    super.key,
    required this.api,
    required this.onComplete,
    required this.onCancel,
  });
  final PasswordRecoveryApi api;
  final VoidCallback onComplete;
  final VoidCallback onCancel;

  @override
  State<PasswordRecoveryFlow> createState() => _PasswordRecoveryFlowState();
}

class _PasswordRecoveryFlowState extends State<PasswordRecoveryFlow> {
  RecoveryRequest? _request;
  String? _proof;
  String? _error;
  bool _busy = false;
  bool _email = false;

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on ApiFailure catch (e) {
      if (!mounted) return;
      if (e.errorCode == 1008) {
        _request = null;
        _proof = null;
      }
      _error = switch (e.errorCode) {
        1005 => 'Kiểm tra lại số điện thoại hoặc email.',
        1006 => 'Mã không đúng hoặc đã hết hạn. Hãy kiểm tra hoặc gửi lại mã.',
        1007 => 'Bạn đã yêu cầu mã gần đây. Vui lòng chờ trước khi thử lại.',
        1008 => 'Yêu cầu đã hết hiệu lực. Vui lòng yêu cầu mã mới.',
        1009 => 'Mật khẩu chưa đạt yêu cầu. Vui lòng chọn mật khẩu khác.',
        1021 => 'Mật khẩu mới không được trùng tên đăng nhập.',
        _ =>
          'Chưa thể khôi phục mật khẩu. Vui lòng thử lại sau hoặc liên hệ nhà trường.',
      };
    } on FormatException {
      _error = 'Máy chủ trả về dữ liệu không hợp lệ. Vui lòng thử lại sau.';
    } on Exception {
      _error = _proof == null
          ? 'Không thể kết nối. Hãy kiểm tra mạng rồi thử lại.'
          : 'Chưa xác nhận được kết quả. Hãy thử đăng nhập bằng mật khẩu mới.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final proof = _proof;
    final request = _request;
    if (proof != null) {
      return NewPasswordScreen(
        recovery: true,
        busy: _busy,
        error: _error,
        onCancel: widget.onCancel,
        onSave: (_, next) => _run(() async {
          await widget.api.reset(proof, next);
          if (!context.mounted || ModalRoute.of(context)?.isCurrent != true) {
            return;
          }
          widget.onComplete();
        }),
      );
    }
    if (request != null) {
      return OtpVerifyScreen(
        key: ObjectKey(request),
        busy: _busy,
        error: _error,
        onCancel: widget.onCancel,
        channel: _email ? 'email' : 'SMS',
        resendAfter: request.resendAfter,
        onVerify: (code) => _run(() async {
          final token = await widget.api.verify(request.id, code);
          if (!mounted) return;
          _proof = token;
          _request = null;
        }),
        onResend: () => _run(() async {
          final updated = await widget.api.resend(request.id);
          if (mounted) _request = updated;
        }),
      );
    }
    return ForgotPasswordScreen(
      allowEmail: true,
      busy: _busy,
      error: _error,
      onCancel: widget.onCancel,
      onSendCode: (identifier) => _run(() async {
        final request = await widget.api.forgot(identifier);
        if (!mounted) return;
        _email = identifier.contains('@');
        _request = request;
      }),
    );
  }
}
