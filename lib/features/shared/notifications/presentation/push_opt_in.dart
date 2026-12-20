import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';

/// Trạng thái bật thông báo đẩy cho mọi màn bên dưới; `null` = không cần nhắc.
class PushOptInScope extends InheritedNotifier<ValueNotifier<PushAccess?>> {
  const PushOptInScope({
    super.key,
    required ValueNotifier<PushAccess?> access,
    required this.enable,
    required super.child,
  }) : super(notifier: access);

  /// Trả về true khi máy đã đăng ký nhận thông báo.
  final Future<bool> Function() enable;

  static PushOptInScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PushOptInScope>();
}

/// Thẻ nhắc ở đầu tab Thông báo; ẩn khi đã bật hoặc không cần nhắc.
class PushOptInCard extends StatelessWidget {
  const PushOptInCard({super.key});

  @override
  Widget build(BuildContext context) {
    final access = PushOptInScope.maybeOf(context)?.notifier?.value;
    if (access == null) return const SizedBox.shrink();
    final (_, title, _) = _content(access);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.space3),
      child: AppCard(
        dense: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              AppIcons.bell,
              size: AppSizes.iconTile,
              color: AppColors.primary,
            ),
            const SizedBox(width: AppSpacing.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.space1),
                  const _PushOptInBody(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lời mời sau đăng nhập.
Future<void> showPushOptInSheet(BuildContext context) {
  final access = PushOptInScope.maybeOf(context)?.notifier?.value;
  if (access == null) return Future.value();
  return showAppBottomSheet<void>(
    context: context,
    title: _content(access).$2,
    builder: (sheetContext) {
      void close() {
        if (sheetContext.mounted) Navigator.of(sheetContext).pop();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PushOptInBody(expand: true, onEnabled: close),
          const SizedBox(height: AppSpacing.space2),
          AppButton(
            label: 'Để sau',
            variant: AppButtonVariant.text,
            onPressed: close,
          ),
        ],
      );
    },
  );
}

(String? action, String title, String message) _content(
  PushAccess access,
) => switch (access) {
  PushAccess.askable => (
    'Bật thông báo',
    'Nhận thông báo của trường',
    'Bật để biết ngay khi có tin mới, kể cả khi không mở CareNest.',
  ),
  // Đã cho phép nhưng máy chưa đăng ký được
  PushAccess.granted => (
    'Thử lại',
    'Chưa bật được thông báo',
    'Kiểm tra kết nối mạng rồi thử lại.',
  ),
  PushAccess.needsInstall => (
    null,
    'Nhận thông báo trên iPhone',
    'Mở trang này bằng Safari, bấm nút Chia sẻ rồi chọn “Thêm vào Màn hình chính”. '
        'Sau đó mở CareNest từ biểu tượng vừa thêm để bật thông báo.',
  ),
  PushAccess.blocked => (
    null,
    'Thông báo đang bị tắt',
    'Điện thoại hoặc trình duyệt đang chặn thông báo của CareNest. '
        'Vào Cài đặt, cho phép CareNest gửi thông báo rồi mở lại CareNest.',
  ),
  PushAccess.unsupported => (
    null,
    'Chưa nhận được thông báo đẩy',
    'Trình duyệt này chưa hỗ trợ. Hãy mở CareNest bằng Chrome trên Android, '
        'hoặc cập nhật iPhone lên iOS 16.4 trở lên.',
  ),
};

class _PushOptInBody extends StatefulWidget {
  const _PushOptInBody({this.expand = false, this.onEnabled});

  final bool expand;
  final VoidCallback? onEnabled;

  @override
  State<_PushOptInBody> createState() => _PushOptInBodyState();
}

class _PushOptInBodyState extends State<_PushOptInBody> {
  bool _enabling = false;

  Future<void> _enable(Future<bool> Function() enable) async {
    // Gọi trước mọi `await`: Safari chỉ mở hộp xin quyền trong thao tác bấm
    final result = enable();
    setState(() => _enabling = true);
    final enabled = await result;
    if (!mounted) return;
    setState(() => _enabling = false);
    if (enabled) widget.onEnabled?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scope = PushOptInScope.maybeOf(context);
    final access = scope?.notifier?.value;
    if (scope == null || access == null) return const SizedBox.shrink();
    final (action, _, message) = _content(access);
    return Column(
      crossAxisAlignment: widget.expand
          ? CrossAxisAlignment.stretch
          : CrossAxisAlignment.start,
      children: [
        Text(
          message,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
        if (action != null) ...[
          const SizedBox(height: AppSpacing.space3),
          AppButton(
            label: action,
            small: !widget.expand,
            expand: widget.expand,
            isLoading: _enabling,
            loadingLabel: 'Đang bật',
            onPressed: () => _enable(scope.enable),
          ),
        ],
      ],
    );
  }
}
