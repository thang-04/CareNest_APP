import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/features/kitchen/food_samples/data/fake_food_sample_source.dart';
import 'package:carenest_app/features/kitchen/food_samples/domain/food_samples.dart';
import 'package:carenest_app/features/kitchen/food_samples/presentation/screens/food_samples_screen.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';

import '../../../helpers/pump_app.dart';

class _RecordingSource extends FakeFoodSampleSource {
  _RecordingSource({this.failSave = false, this.disposalError})
    : super(delay: Duration.zero);

  bool failSave;
  final ApiFailure? disposalError;
  final saved = <(int?, List<DishNoteInput>)>[];
  final disposed = <int>[];

  @override
  Future<FoodSampleDay> saveSample({
    required String session,
    int? sampleId,
    required List<DishNoteInput> dishes,
  }) async {
    saved.add((sampleId, dishes));
    if (failSave) {
      failSave = false;
      throw StateError('mất mạng');
    }
    return super.saveSample(
      session: session,
      sampleId: sampleId,
      dishes: dishes,
    );
  }

  @override
  Future<FoodSampleDay> recordDisposal(int sampleId) {
    disposed.add(sampleId);
    if (disposalError case final error?) return Future.error(error);
    return super.recordDisposal(sampleId);
  }
}

class _DaySource extends FakeFoodSampleSource {
  _DaySource(this.day);
  final FoodSampleDay day;

  @override
  Future<FoodSampleDay> loadToday() async => day;
}

Future<void> pumpSamples(
  WidgetTester tester, {
  FoodSampleSource? source,
  bool openDisposal = false,
  double textScale = 1,
}) async {
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: FoodSamplesScreen(
        source: source ?? FakeFoodSampleSource(delay: Duration.zero),
        openDisposal: openDisposal,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder dish(int id) => find.byKey(ValueKey('sample-dish-$id'));
Finder field(int index) => find.byType(TextField).at(index);
Finder disposal(int id) => find.byKey(ValueKey('disposal-$id'));
Finder disposeButton(int id) => find.descendant(
  of: disposal(id),
  matching: find.widgetWithText(AppButton, 'Ghi hủy mẫu'),
);

Future<void> tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      target,
      120,
      scrollable: find.byType(Scrollable).first,
    );
  }
  final element = tester.element(target);
  await Scrollable.ensureVisible(element, alignment: 0.35);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Đủ thông tin vẫn chờ hiệu phó chốt bữa', (tester) async {
    final day = DateTime(2026, 11, 30);
    await pumpSamples(
      tester,
      source: _DaySource(
        FoodSampleDay(
          date: day,
          campusLabel: '',
          toDispose: const [],
          sessions: const [
            SampleSession(
              session: 'LUNCH',
              label: 'Bữa trưa',
              dishes: [SampleDish(id: 2, name: 'Cháo')],
            ),
          ],
        ),
      ),
    );
    expect(find.text('Chờ hiệu phó chốt suất ăn của bữa này.'), findsOneWidget);
    await tap(tester, dish(2));
    for (final entry in ['100 g', '4 °C', 'Hộp inox'].asMap().entries) {
      await tester.enterText(field(entry.key), entry.value);
    }
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<AppButton>(find.widgetWithText(AppButton, 'Lưu mẫu bữa trưa'))
          .onPressed,
      isNull,
    );
  });
  testWidgets('Lọc ngày chỉ xem mẫu của ngày chọn và quay về hôm nay', (
    tester,
  ) async {
    await pumpSamples(tester);
    await tester.tap(find.byTooltip('Ngày trước'));
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.semanticLabel == 'Đã ghi đủ',
      ),
      findsWidgets,
    );
    expect(find.text('Về hôm nay'), findsOneWidget);
    await tester.tap(find.text('Về hôm nay'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ngày sau'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có mẫu đã ghi'), findsOneWidget);
    await tester.tap(find.text('Về hôm nay'));
    await tester.pumpAndSettle();
    expect(find.text('Cần hủy'), findsOneWidget);
  });
  testWidgets('Đổi tab giữ bản nháp và chỉ mở một món mỗi lần', (tester) async {
    await pumpSamples(tester);
    expect(find.text('Đã ghi đủ 0/3 món'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);

    await tap(tester, dish(21));
    expect(find.byType(TextField), findsNWidgets(3));
    expect(tester.widget<TextField>(field(1)).controller!.text, '0–5');
    expect(
      tester.widget<TextField>(field(2)).controller!.text,
      'Hộp inox có nắp',
    );
    await tester.enterText(field(0), '150 g');
    await tester.pumpAndSettle();
    expect(find.text('Đã ghi đủ 1/3 món'), findsOneWidget);
    await tap(tester, dish(22));
    expect(find.byType(TextField), findsNWidgets(3));
    expect(tester.widget<TextField>(field(0)).controller!.text, isEmpty);

    await tap(tester, find.text('Bữa xế'));
    expect(find.text('Sữa chua chuối'), findsOneWidget);
    expect(find.text('Lưu mẫu bữa xế'), findsOneWidget);
    await tap(tester, find.text('Bữa trưa'));
    await tap(tester, dish(21));
    expect(tester.widget<TextField>(field(0)).controller!.text, '150 g');
  });

  testWidgets('Lỗi lưu giữ chữ, lưu lại hiện giờ lấy mẫu và mốc hủy', (
    tester,
  ) async {
    final source = _RecordingSource(failSave: true);
    await pumpSamples(tester, source: source);
    await tap(tester, dish(21));
    await tester.enterText(field(0), '150 g');
    await tester.pumpAndSettle();
    final save = find.widgetWithText(AppButton, 'Lưu mẫu bữa trưa');
    expect(tester.widget<AppButton>(save).onPressed, isNull);
    for (final id in [22, 23]) {
      await tap(tester, dish(id));
      await tester.enterText(field(0), '150 g');
      await tester.pumpAndSettle();
    }
    await tap(tester, find.text('Lưu mẫu bữa trưa'));
    expect(find.textContaining('Chưa lưu được mẫu'), findsOneWidget);
    expect(tester.widget<TextField>(field(0)).controller!.text, '150 g');

    await tap(tester, find.text('Lưu mẫu bữa trưa'));
    expect(source.saved, hasLength(2));
    expect(source.saved.last.$2.first.weight, '150 g');
    expect(find.text('Chờ duyệt lưu mẫu'), findsOneWidget);
    expect(find.text('Lấy mẫu 10:50 · 3 món'), findsOneWidget);
    expect(find.text('Đủ 24 giờ lúc 10:50 ngày 13/10'), findsOneWidget);
  });

  testWidgets('Chọn phụ sáng và sửa đúng bản, giữ giờ lấy mẫu', (tester) async {
    final source = _RecordingSource();
    await pumpSamples(tester, source: source);
    await tap(tester, find.text('Phụ sáng'));
    expect(find.text('Lấy mẫu 08:05 · 1 món'), findsOneWidget);
    await tap(tester, find.text('Sửa lưu mẫu bữa phụ sáng'));
    await tap(tester, dish(11));
    expect(tester.widget<TextField>(field(0)).controller!.text, '150 ml');
    await tap(tester, find.text('Hủy sửa'));
    expect(find.text('Sửa lưu mẫu bữa phụ sáng'), findsOneWidget);

    await tap(tester, find.text('Sửa lưu mẫu bữa phụ sáng'));
    await tap(tester, dish(11));
    await tester.enterText(field(0), '200 ml');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Lưu thay đổi'));
    expect(source.saved.single.$1, 1);
    expect(find.text('200 ml · Hộp inox có nắp · 0–5 °C'), findsOneWidget);
    expect(find.text('Lấy mẫu 08:05 · 1 món'), findsOneWidget);
  });

  testWidgets('Chọn đúng bản khi một bữa có nhiều mẫu', (tester) async {
    final day = DateTime(2026, 11, 28);
    FoodSample sample(int id) => FoodSample(
      id: id,
      date: day,
      session: 'LUNCH',
      sessionLabel: 'Bữa trưa',
      sampledAt: day,
      dishes: [SampleDish(id: id, name: 'Món $id', weight: '$id g')],
      status: SampleStatus.recorded,
      disposableFrom: day.add(const Duration(days: 1)),
    );
    await pumpSamples(
      tester,
      source: _DaySource(
        FoodSampleDay(
          date: day,
          campusLabel: '',
          toDispose: const [],
          sessions: [
            SampleSession(
              session: 'LUNCH',
              label: 'Bữa trưa',
              dishes: const [SampleDish(id: 2, name: 'Món 2')],
              sample: sample(1),
              otherSamples: [sample(2)],
            ),
          ],
        ),
      ),
    );
    final second = find.byKey(const ValueKey('sample-2'));
    await tap(
      tester,
      find.descendant(of: second, matching: find.text('Sửa lưu mẫu bữa trưa')),
    );
    expect(dish(1), findsNothing);
    await tap(tester, dish(2));
    expect(tester.widget<TextField>(field(0)).controller!.text, '2 g');
  });

  testWidgets('Mở Cần hủy, xác nhận rồi hiện giờ ghi hủy', (tester) async {
    final source = _RecordingSource();
    await pumpSamples(tester, source: source, openDisposal: true);
    expect(find.text('Lưu mẫu bữa trưa'), findsNothing);
    await tap(tester, disposeButton(3));
    expect(find.text('Ghi hủy mẫu bữa trưa 11/10?'), findsOneWidget);
    await tap(tester, find.text('Để sau'));
    expect(source.disposed, isEmpty);
    await tap(tester, disposeButton(3));
    await tap(
      tester,
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Ghi hủy mẫu'),
      ),
    );
    expect(source.disposed, [3]);
    expect(find.text('Bếp đã ghi hủy lúc 10:50 ngày 12/10.'), findsOneWidget);
    expect(disposeButton(3), findsNothing);
  });

  testWidgets('Nút khóa trước mốc rồi tự bật đúng mốc 24 giờ', (tester) async {
    final now = DateTime(2026, 11, 28, 10, 40);
    final elapsed = tester.binding.clock.now();
    final sample = FoodSample(
      id: 3,
      date: DateTime(2026, 11, 27),
      session: 'LUNCH',
      sessionLabel: 'Bữa trưa',
      sampledAt: now.subtract(const Duration(days: 1)),
      dishes: const [],
      status: SampleStatus.approved,
      disposableFrom: now.add(const Duration(seconds: 2)),
      clock: () => now.add(tester.binding.clock.now().difference(elapsed)),
    );
    await pumpSamples(
      tester,
      openDisposal: true,
      source: _DaySource(
        FoodSampleDay(
          date: now,
          campusLabel: '',
          sessions: const [],
          toDispose: [sample],
          isDayOff: true,
        ),
      ),
    );
    expect(find.text('Đủ 24 giờ lúc 10:40 ngày 28/11'), findsOneWidget);
    expect(tester.widget<AppButton>(disposeButton(3)).onPressed, isNull);
    await tester.pump(
      elapsed
          .add(const Duration(seconds: 2))
          .difference(tester.binding.clock.now()),
    );
    expect(tester.widget<AppButton>(disposeButton(3)).onPressed, isNotNull);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<AppButton>(disposeButton(3)).onPressed, isNotNull);
  });

  for (final (code, message) in [
    (6062, 'Chưa đủ 24 giờ kể từ lúc lấy mẫu'),
    (6047, 'Biên bản Mẫu 5 đã ký'),
  ]) {
    testWidgets('Hiện lỗi BE $code ngay trên thẻ hủy', (tester) async {
      await pumpSamples(
        tester,
        openDisposal: true,
        source: _RecordingSource(disposalError: ApiFailure(409, message, code)),
      );
      await tap(tester, disposeButton(3));
      await tap(
        tester,
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('Ghi hủy mẫu'),
        ),
      );
      expect(
        find.descendant(of: disposal(3), matching: find.text(message)),
        findsOneWidget,
      );
    });
  }

  testWidgets('Ngày nghỉ giữ được tab Cần hủy', (tester) async {
    await pumpSamples(
      tester,
      source: FakeFoodSampleSource(mode: FakeMode.empty, delay: Duration.zero),
    );
    expect(find.text('Hôm nay trường nghỉ'), findsOneWidget);
    expect(find.text('Phụ sáng'), findsNothing);
    await tap(tester, find.text('Cần hủy'));
    expect(find.text('Không có mẫu cần hủy'), findsOneWidget);
  });

  testWidgets('Chữ 200% không tràn khi mở món và khi sang tab hủy', (
    tester,
  ) async {
    await pumpSamples(tester, textScale: 2);
    expect(tester.takeException(), isNull);
    await tap(tester, dish(21));
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('Cần hủy'));
    expect(tester.takeException(), isNull);
  });
}
