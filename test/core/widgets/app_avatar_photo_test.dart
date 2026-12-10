import 'dart:convert';
import 'dart:typed_data';

import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Uses the matching portrait, falls back after a missing photo', (
    tester,
  ) async {
    final paths = <String>[];
    Future<Uint8List> load(String path) async {
      paths.add(path);
      if (path != '/children/12/photo') throw StateError('Missing photo');
      return base64Decode(
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+a8eUAAAAASUVORK5CYII=',
      );
    }

    Future<void> show(String id) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AvatarPhotoScope(
            load: load,
            generation: 1,
            child: AppAvatar(name: 'An Binh', childId: id),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show('12');
    expect(find.byType(Image), findsOneWidget);
    expect(find.text('AB'), findsNothing);
    await show('13');
    expect(find.byType(Image), findsNothing);
    expect(find.text('AB'), findsOneWidget);
    expect(paths, ['/children/12/photo', '/children/13/photo']);
  });
}
