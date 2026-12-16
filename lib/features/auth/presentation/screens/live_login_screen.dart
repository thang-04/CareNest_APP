import 'package:flutter/material.dart';
import 'package:carenest_app/core/config/app_info.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_text_field.dart';
import 'package:carenest_app/core/widgets/brand/app_logo.dart';
import 'package:carenest_app/core/integration/mobile_auth_gateway.dart';

class LiveLoginScreen extends StatefulWidget {
  const LiveLoginScreen({
    super.key,
    this.signIn,
    this.signInWithPassword,
    this.setupPassword,
    this.initialIdentifier,
    this.onForgotPassword,
    this.onPreview,
    this.onActivate,
    this.notice,
  });
  final Future<void> Function()? signIn;
  final Future<void> Function(String identifier, String password)?
  signInWithPassword;
  final Future<void> Function(String changeToken, String password)?
  setupPassword;
  final String? initialIdentifier;
  final Future<bool> Function()? onForgotPassword;
  final VoidCallback? onPreview;

  /// Phụ huynh nhận mã kích hoạt qua SMS (AUTH-18, ADR-0026).
  final VoidCallback? onActivate;

  /// Lý do về màn này, vd. phiên đã hết (Q10).
  final String? notice;
  @override
  State<LiveLoginScreen> createState() => _LiveLoginScreenState();
}

class _LiveLoginScreenState extends State<LiveLoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController(); // carenest:allow-secret — bộ nhập
  final _newPassword =
      TextEditingController(); // carenest:allow-secret — bộ nhập
  final _confirmPassword =
      TextEditingController(); // carenest:allow-secret — bộ nhập
  String? _changeToken;
  bool busy = false;
  bool _recovered = false;
  Object? error;

  bool get _formMode => widget.signInWithPassword != null;

  @override
  void initState() {
    super.initState();
    _identifier.text = widget.initialIdentifier ?? '';
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (_recovered) setState(() => _recovered = false);
    if (_formMode &&
        (_identifier.text.trim().isEmpty ||
            (_changeToken == null && _password.text.isEmpty))) {
      setState(() => error = 'Nhập số điện thoại và mật khẩu.');
      return;
    }
    if (_changeToken != null &&
        (_newPassword.text.length < 8 ||
            _newPassword.text != _confirmPassword.text)) {
      setState(
        () => error = 'Mật khẩu mới cần ít nhất 8 ký tự và hai ô phải khớp.',
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (!_formMode) {
        await widget.signIn!();
      } else if (_changeToken != null) {
        final next = _newPassword.text;
        await widget.setupPassword!(_changeToken!, next);
        _changeToken = null;
        _password.clear();
        try {
          await widget.signInWithPassword!(_identifier.text.trim(), next);
        } finally {
          _newPassword.clear();
          _confirmPassword.clear();
        }
      } else {
        await widget.signInWithPassword!(
          _identifier.text.trim(),
          _password.text,
        );
        _password.clear();
      }
    } on PasswordSetupRequired catch (challenge) {
      if (mounted) setState(() => _changeToken = challenge.changeToken);
      _password.clear();
    } on GatewayAuthException catch (failure) {
      if (failure.status == 401 && _changeToken != null) {
        _changeToken = null;
        _newPassword.clear();
        _confirmPassword.clear();
        if (mounted) {
          setState(
            () => error = 'Mã đặt mật khẩu đã hết hạn. Vui lòng đăng nhập lại.',
          );
        }
      } else if (mounted) {
        setState(() => error = failure);
      }
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openRecovery() async {
    if (busy) return;
    _password.clear();
    setState(() {
      error = null;
      _recovered = false;
    });
    final recovered = await widget.onForgotPassword!();
    if (mounted && recovered) setState(() => _recovered = true);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodyMedium?.copyWith(color: AppColors.textMuted);
    const logoInset = AppSpacing.space2;
    final radius = BorderRadius.circular(AppRadius.xxl);
    if (_formMode) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Center(child: AppLogo(size: 140)),
                    const SizedBox(height: AppSpacing.space2),
                    Text(
                      AppInfo.schoolName,
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                    const SizedBox(height: AppSpacing.space6),
                    _card(context),
                    const SizedBox(height: AppSpacing.space4),
                    Text(
                      'Phiên bản v${AppInfo.version}',
                      textAlign: TextAlign.center,
                      style: muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        // Khối đăng nhập hơi cao hơn giữa (1 phần trống trên, 2 phần dưới); màn thấp thì cuộn
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.pagePadding),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Spacer(),
                          // Ảnh logo có nền trắng: đặt trong ô trắng bo góc như màn mẫu
                          Center(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: radius,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.all(logoInset),
                                child: AppLogo(size: 140),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.space2),
                          Text(
                            AppInfo.schoolName,
                            textAlign: TextAlign.center,
                            style: muted,
                          ),
                          const SizedBox(height: AppSpacing.space6),
                          _card(context),
                          const Spacer(flex: 2),
                          const SizedBox(height: AppSpacing.space4),
                          Text(
                            'Phiên bản v${AppInfo.version}',
                            textAlign: TextAlign.center,
                            style: muted,
                          ),
                          if (widget.onPreview != null)
                            TextButton(
                              onPressed: widget.onPreview,
                              child: const Text('Xem thử theo vai trò'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Đăng nhập', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: AppSpacing.space4),
        if (_formMode) ...[
          Text(
            _changeToken == null
                ? 'Nhập tài khoản do nhà trường cấp.'
                : 'Đặt mật khẩu mới để tiếp tục.',
          ),
          const SizedBox(height: AppSpacing.space4),
        ],
        if (_recovered) ...[
          const AppBanner(
            kind: AppBannerKind.success,
            message: 'Đã đặt lại mật khẩu. Hãy đăng nhập bằng mật khẩu mới.',
          ),
          const SizedBox(height: AppSpacing.space4),
        ] else if (widget.notice != null) ...[
          AppBanner(kind: AppBannerKind.warning, message: widget.notice!),
          const SizedBox(height: AppSpacing.space4),
        ],
        if (error != null) ...[
          Text(
            '$error',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: AppSpacing.space4),
        ],
        if (_formMode) ...[
          AppTextField(
            label: 'Số điện thoại',
            controller: _identifier,
            enabled: !busy && _changeToken == null,
            keyboardType: TextInputType.text,
            autofillHints: const [AutofillHints.username],
          ),
          const SizedBox(height: AppSpacing.space4),
          if (_changeToken == null)
            AppTextField(
              label: 'Mật khẩu',
              controller: _password,
              isPassword: true,
              enabled: !busy,
              autofillHints: const [AutofillHints.password],
            )
          else ...[
            AppTextField(
              label: 'Mật khẩu mới',
              controller: _newPassword,
              isPassword: true,
              enabled: !busy,
              autofillHints: const [AutofillHints.newPassword],
            ),
            const SizedBox(height: AppSpacing.space4),
            AppTextField(
              label: 'Nhập lại mật khẩu mới',
              controller: _confirmPassword,
              isPassword: true,
              enabled: !busy,
            ),
          ],
          const SizedBox(height: AppSpacing.space4),
        ],
        AppButton(
          label: _changeToken == null ? 'Đăng nhập' : 'Đặt mật khẩu mới',
          loadingLabel: 'Đang đăng nhập…',
          isLoading: busy,
          expand: true,
          onPressed: submit,
        ),
        if (_changeToken == null && widget.onForgotPassword != null)
          AppLinkButton(
            label: 'Quên mật khẩu?',
            onPressed: busy ? null : _openRecovery,
          ),
        if (widget.onActivate != null)
          AppLinkButton(
            label: 'Kích hoạt tài khoản mới',
            onPressed: busy ? null : widget.onActivate,
          ),
      ],
    ),
  );
}
