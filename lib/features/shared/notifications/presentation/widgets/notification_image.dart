import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_photo_placeholder.dart';

/// Ảnh đính kèm hiện thẳng trong thông báo, giữ tỉ lệ gốc; chạm để xem toàn màn.
class NotificationImage extends StatelessWidget {
  const NotificationImage({
    super.key,
    required this.fileName,
    required this.load,
    required this.onRetry,
    required this.onOpen,
  });

  final String fileName;

  /// Gọi khi ảnh tới gần vùng nhìn thấy; màn giữ kết quả để cuộn không tải lại.
  final Future<Uint8List> Function() load;
  final VoidCallback onRetry;
  final void Function(Uint8List bytes) onOpen;

  Widget _error() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppBanner(
        kind: AppBannerKind.danger,
        message: 'Chưa tải được ảnh $fileName.',
      ),
      AppLinkButton(label: 'Thử lại', onPressed: onRetry),
    ],
  );

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: load(),
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const AppPhotoPlaceholder();
      }
      final image = snapshot.data;
      if (image == null) return _error();
      return LayoutBuilder(
        builder: (context, constraints) => Image.memory(
          image,
          width: constraints.maxWidth,
          fit: BoxFit.fitWidth,
          // Giải mã vừa bề ngang màn, ảnh chụp gốc tới 10 MB
          cacheWidth:
              (constraints.maxWidth * MediaQuery.devicePixelRatioOf(context))
                  .round(),
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => _error(),
          frameBuilder: (context, child, frame, _) => frame == null
              ? const AppPhotoPlaceholder()
              : Semantics(
                  container: true,
                  button: true,
                  image: true,
                  label: 'Xem ảnh $fileName',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    child: GestureDetector(
                      onTap: () => onOpen(image),
                      child: child,
                    ),
                  ),
                ),
        ),
      );
    },
  );
}
