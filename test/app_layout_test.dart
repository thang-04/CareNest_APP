import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/app.dart';

import 'helpers/pump_app.dart';

void main() {
  testWidgets('App reserves the bottom system inset for every route', (
    tester,
  ) async {
    usePhoneSize(tester);
    const systemBar = FakeViewPadding(bottom: 48);
    tester.view.padding = systemBar;
    tester.view.viewPadding = systemBar;

    await tester.pumpWidget(const CareNestApp());
    await tester.pumpAndSettle();

    final navigator = find.byType(Navigator).first;
    expect(tester.getBottomLeft(navigator).dy, 752);

    tester.view.padding = const FakeViewPadding();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(navigator).dy, 800);
    expect(tester.takeException(), isNull);
  });
}
