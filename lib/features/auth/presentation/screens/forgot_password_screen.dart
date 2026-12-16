import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/layouts/app_bottom_dock.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_text_field.dart';
import 'package:carenest_app/features/auth/presentation/widgets/auth_not_connected.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({
    super.key,
    this.onSendCode,
    this.allowEmail = false,
    this.busy = false,
    this.error,
    this.onCancel,
  });
  final bool allowEmail;

  /// Null ⇒ chưa nối máy chủ: hiện banner thay vì giả vờ đã gửi.
  final ValueChanged<String>? onSendCode;

  final bool busy;
  final String? error;
  final VoidCallback? onCancel;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _identifier = TextEditingController();
  String? _error;
  bool _showNotConnected = false;

  @override
  void dispose() {
    _identifier.dispose();
    super.dispose();
  }

  void _submit() {
    final identifier = _identifier.text.trim();
    setState(() {
      _error = identifier.isEmpty
          ? (widget.allowEmail
                ? 'Nhập số điện thoại hoặc email.'
                : 'Nhập số điện thoại.')
          : null;
      _showNotConnected = false;
    });
    if (_error != null) return;
    final onSendCode = widget.onSendCode;
    if (onSendCode == null) {
      setState(() => _showNotConnected = true);
      return;
    }
    onSendCode(identifier);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        leading: widget.onCancel == null
            ? null
            : BackButton(onPressed: widget.onCancel),
        title: const Text('Quên mật khẩu'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pagePadding),
        children: [
          Text(
            widget.allowEmail
                ? 'Phụ huynh nhập số điện thoại đăng nhập để nhận mã qua SMS. Giáo viên và nhân viên bếp nhập email đã đăng ký. Nếu chưa có email, hãy liên hệ nhà trường.'
                : 'Nhập số điện thoại đã đăng ký với nhà trường. CareNest sẽ gửi mã OTP gồm 6 số qua SMS.',
            style: textTheme.bodyLarge?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.space6),
          if (widget.error != null) ...[
            AppBanner(kind: AppBannerKind.danger, message: widget.error!),
            const SizedBox(height: AppSpacing.space4),
          ],
          if (_showNotConnected) ...[
            authNotConnectedBanner,
            const SizedBox(height: AppSpacing.space4),
          ],
          AppTextField(
            enabled: !widget.busy,
            label: widget.allowEmail
                ? 'Số điện thoại hoặc email'
                : 'Số điện thoại',
            labelSuffix: '*',
            hint: widget.allowEmail
                ? 'Nhập số điện thoại hoặc email'
                : 'Nhập số điện thoại',
            controller: _identifier,
            errorText: _error,
            leadingIcon: AppIcons.phone,
            keyboardType: widget.allowEmail
                ? TextInputType.text
                : TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: widget.allowEmail
                ? const [AutofillHints.username]
                : const [AutofillHints.telephoneNumber],
          ),
        ],
      ),
      bottomNavigationBar: AppBottomDock(
        children: [
          AppButton(
            label: 'Gửi mã OTP',
            expand: true,
            isLoading: widget.busy,
            loadingLabel: 'Đang yêu cầu mã…',
            onPressed: widget.busy ? null : _submit,
          ),
        ],
      ),
    );
  }
}
