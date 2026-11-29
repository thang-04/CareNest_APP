import 'dart:typed_data';
import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';

class AvatarPhotoScope extends InheritedWidget {
  const AvatarPhotoScope({
    super.key,
    required this.load,
    required this.generation,
    required super.child,
  });
  final Future<Uint8List> Function(String path)? load;
  final int generation;
  @override
  bool updateShouldNotify(AvatarPhotoScope oldWidget) =>
      oldWidget.generation != generation || oldWidget.load != load;
}

/// Avatar chữ cái, màu theo tên giống web `avatarTone`/`initials` (DESIGN.md §B4.4).
/// Không dùng ảnh trẻ trong mock/test (AGENTS.md nguyên tắc 4).
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.name,
    this.photoPath,
    this.childId,
    this.size = AppSizes.avatar,
  });

  final String? photoPath;
  final String? childId;
  final String name;
  final double size;

  /// Tổng mã UTF-16 đầu của từng ký tự mod 5, khớp `[...name].reduce(charCodeAt(0))` của web.
  static int toneOf(String name) {
    var sum = 0;
    for (final rune in name.runes) {
      sum += rune > 0xFFFF ? ((rune - 0x10000) >> 10) + 0xD800 : rune;
    }
    return sum % 5;
  }

  /// Chữ đầu của hai từ cuối, viết hoa (web `initials`).
  static String initialsOf(String name) {
    final words = name.split(' ').where((word) => word.isNotEmpty).toList();
    final lastTwo = words.length > 2 ? words.sublist(words.length - 2) : words;
    return lastTwo
        .map((word) => String.fromCharCode(word.runes.first))
        .join()
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tone = toneOf(name);
    final fallback = ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.avatarBackgrounds[tone],
          shape: BoxShape.circle,
        ),
        child: Text(
          initialsOf(name),
          style: TextStyle(
            fontSize: size * 0.36,
            fontWeight: FontWeight.w700,
            color: AppColors.avatarForegrounds[tone],
          ),
        ),
      ),
    );
    final path =
        photoPath ?? (childId == null ? null : '/children/$childId/photo');
    final scope = context
        .dependOnInheritedWidgetOfExactType<AvatarPhotoScope>();
    final load = scope?.load;
    if (path == null || load == null) return fallback;
    return _Portrait(
      key: ValueKey((scope!.generation, path, load)),
      load: () => load(path),
      size: size,
      fallback: fallback,
    );
  }
}

class _Portrait extends StatefulWidget {
  const _Portrait({
    super.key,
    required this.load,
    required this.size,
    required this.fallback,
  });
  final Future<Uint8List> Function() load;
  final double size;
  final Widget fallback;
  @override
  State<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<_Portrait> {
  late final photo = widget.load();
  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: photo,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return SizedBox.square(dimension: widget.size);
      }
      final bytes = snapshot.data;
      if (bytes == null || bytes.isEmpty) return widget.fallback;
      return ClipOval(
        child: Image.memory(
          bytes,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, _, _) => widget.fallback,
        ),
      );
    },
  );
}
