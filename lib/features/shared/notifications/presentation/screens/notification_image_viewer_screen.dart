import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/features/shared/notifications/domain/app_notification.dart';

/// Xem ảnh đính kèm toàn màn; phóng to bằng hai ngón, nút lưu về máy.
class NotificationImageViewerScreen extends StatefulWidget {
  const NotificationImageViewerScreen({
    super.key,
    required this.file,
    required this.bytes,
    required this.source,
  });

  final NotificationAttachment file;
  final Uint8List bytes;
  final NotificationSource source;

  @override
  State<NotificationImageViewerScreen> createState() =>
      _NotificationImageViewerScreenState();
}

class _NotificationImageViewerScreenState
    extends State<NotificationImageViewerScreen> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await widget.source.saveAttachment(widget.file);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        tooltip: 'Đóng',
        onPressed: () => Navigator.of(context).pop(),
        icon: const Icon(AppIcons.close),
      ),
      title: Text(widget.file.fileName),
      actions: [
        IconButton(
          tooltip: 'Lưu ảnh về máy',
          onPressed: _saving ? null : _save,
          icon: const Icon(AppIcons.download),
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_failed)
            Padding(
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              child: AppBanner(
                kind: AppBannerKind.danger,
                message:
                    'Chưa tải được tệp ${widget.file.fileName}. Thử lại sau.',
              ),
            ),
          Expanded(
            child: Semantics(
              container: true,
              image: true,
              label: 'Ảnh ${widget.file.fileName}',
              excludeSemantics: true,
              child: InteractiveViewer(
                maxScale: 5,
                child: SizedBox.expand(
                  child: Image.memory(widget.bytes, fit: BoxFit.contain),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
