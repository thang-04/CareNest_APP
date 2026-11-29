import 'package:flutter/material.dart';
import 'package:carenest_app/core/config/app_info.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/brand/app_logo.dart';

class LiveLoginScreen extends StatefulWidget {
  const LiveLoginScreen({
    super.key,
    required this.signIn,
    this.onPreview,
    this.onActivate,
    this.notice,
  });
  final Future<void> Function() signIn;
  final VoidCallback? onPreview;

  /// Phụ huynh nhận mã kích hoạt qua SMS (AUTH-18, ADR-0026).
  final VoidCallback? onActivate;

  /// Lý do về màn này, vd. phiên đã hết (Q10).
  final String? notice;
  @override
  State<LiveLoginScreen> createState() => _LiveLoginScreenState();
}

class _LiveLoginScreenState extends State<LiveLoginScreen> {
  bool busy = false;
  Object? error;
  Future<void> submit() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.signIn();
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodyMedium?.copyWith(color: AppColors.textMuted);
    const logoInset = AppSpacing.space2;
    final radius = BorderRadius.circular(AppRadius.xxl);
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
        if (widget.notice != null) ...[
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
        AppButton(
          label: 'Đăng nhập',
          loadingLabel: 'Đang đăng nhập…',
          isLoading: busy,
          expand: true,
          onPressed: submit,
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
