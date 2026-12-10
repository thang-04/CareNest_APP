import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_button.dart';

/// Số nhà trường nhận yêu cầu cấp lại mã, đặt bằng `--dart-define=CARENEST_SCHOOL_PHONE=...`.
const schoolContactPhone = String.fromEnvironment('CARENEST_SCHOOL_PHONE');

/// Chỉ đường khi phụ huynh mất mã; chỉ nhà trường cấp lại được (BE AUTH-18).
class SchoolContact extends StatelessWidget {
  const SchoolContact({super.key, required this.phone});

  /// Rỗng ⇒ không hiện nút gọi.
  final String phone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const AppBanner(
        message:
            'Mất tin nhắn, mã hết hạn hoặc không nhận được mã? '
            'Liên hệ nhà trường để được cấp lại mã.',
      ),
      if (phone.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.space2),
        AppButton(
          label: 'Gọi nhà trường: $phone',
          icon: AppIcons.call,
          variant: AppButtonVariant.secondary,
          expand: true,
          // Máy không gọi được thì số vẫn đọc được trên nút
          onPressed: () => launchUrl(Uri(scheme: 'tel', path: phone)),
        ),
      ],
    ],
  );
}
