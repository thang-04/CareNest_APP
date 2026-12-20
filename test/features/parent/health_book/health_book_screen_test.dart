import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/features/parent/health_book/data/fake_health_book_source.dart';
import 'package:carenest_app/features/parent/health_book/domain/health_book.dart';
import 'package:carenest_app/features/parent/health_book/presentation/screens/health_book_screen.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';
import 'package:carenest_app/features/parent/school_year/data/fake_child_school_year_source.dart';
import 'package:carenest_app/features/parent/school_year/presentation/parent_selected_year.dart';
import 'package:carenest_app/features/teacher/daily_health/domain/daily_health.dart';

import '../../../helpers/pump_app.dart';

Future<List<String>> pumpBook(
  WidgetTester tester, {
  String childId = 'child-1',
  double textScale = 1,
  HealthBookTab tab = HealthBookTab.rounds,
  HealthBookSource source = const FakeHealthBookSource(delay: Duration.zero),
}) async {
  final opened = <String>[];
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: HealthBookScreen(
        child: FakeParentHomeSource.childById(childId),
        initialTab: tab,
        source: source,
        today: DateTime(2026, 11, 28),
        onOpenExam: opened.add,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return opened;
}

Finder note(String text) => find.textContaining(text, findRichText: true);

void main() {
  testWidgets('Sổ sức khỏe: 4 tab; kỳ cân đo mới nhất mở sẵn, kỳ cũ đóng', (
    tester,
  ) async {
    await pumpBook(tester);
    expect(find.text('Sức khỏe'), findsOneWidget);
    final tabs = ['Hằng ngày', 'Kỳ cân đo', 'Đợt khám', 'Xu hướng'];
    final positions = [
      for (final tab in tabs) tester.getCenter(find.text(tab).first).dx,
    ];
    expect(positions, [...positions]..sort());
    expect(find.text('Cân đo định kỳ tháng 10/2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Chiều cao: 104 cm'), findsOneWidget);
    expect(find.bySemanticsLabel('Cân nặng: 17,2 kg'), findsOneWidget);
    expect(note('Cân sau bữa ăn sáng.'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Cân đo định kỳ tháng 4/2026'),
      200,
    );
    expect(note('Bé vừa khỏi ốm'), findsNothing);
  });

  testWidgets('Mở từ thông báo: ngày ghi nhận, kể cả khi ngày máy chậm hơn', (
    tester,
  ) async {
    for (final today in [DateTime(2026, 12, 5), DateTime(2026, 11, 20)]) {
      final source = _DailySource();
      usePhoneSize(tester);
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(today),
          theme: buildLightTheme(),
          home: HealthBookScreen(
            child: FakeParentHomeSource.childById('child-1'),
            source: source,
            today: today,
            initialDay: DateTime(2026, 11, 28),
            onOpenExam: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(source.dates, [DateTime(2026, 11, 28)]);
      expect(find.text('Ngày 28/11/2026'), findsOneWidget);
      await tester.tap(find.text('Ngày 28/11/2026'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('Năm học nằm cạnh tên, đổi năm giữ tab Hằng ngày', (
    tester,
  ) async {
    ParentSelectedYear.reset();
    addTearDown(ParentSelectedYear.reset);
    usePhoneSize(tester, textScale: 2);
    final child = FakeParentHomeSource.childById('child-1');
    final source = _DailySource();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: ParentYearGate(
          childId: child.id,
          source: const FakeChildSchoolYearSource(),
          builder: (year) => HealthBookScreen(
            child: child,
            year: year,
            today: DateTime(2026, 11, 28),
            source: source,
            initialTab: HealthBookTab.rounds,
            onOpenExam: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final year = find.text('2026-2027');
    final name = find.text(child.fullName);
    expect(tester.getTopLeft(year).dx, greaterThan(tester.getTopLeft(name).dx));
    expect(find.byIcon(AppIcons.calendar), findsNothing);
    expect(source.dates, isEmpty);
    await tester.tap(find.text('Hằng ngày'));
    await tester.pumpAndSettle();
    expect(source.dates, [DateTime(2026, 11, 28)]);
    await tester.tap(year);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Năm học 2025–2026'));
    await tester.pumpAndSettle();
    expect(find.text('2025-2026'), findsOneWidget);
    expect(find.text('Ngày 31/05/2026'), findsOneWidget);
    expect(source.dates.last, DateTime(2026, 5, 31));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Hằng ngày: xem giờ và xử trí, chọn ngày không có ghi nhận', (
    tester,
  ) async {
    final source = _DailySource();
    await pumpBook(tester, source: source, tab: HealthBookTab.daily);
    expect(find.text('09:15'), findsOneWidget);
    expect(find.text('Xử trí: Theo dõi tại lớp'), findsOneWidget);
    expect(find.text('Nơi chuyển đến: Cơ sở y tế kiểm thử'), findsOneWidget);
    expect(find.text('Giờ chuyển: 08:40'), findsOneWidget);
    expect(
      find.text('Người đi cùng: Cô kiểm thử · 0900000000'),
      findsOneWidget,
    );
    expect(find.text('Chưa đo thân nhiệt'), findsOneWidget);
    expect(source.dates, [DateTime(2026, 11, 28)]);
    await tester.tap(find.text('Ngày 28/11/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('27'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(source.dates.last, DateTime(2026, 11, 27));
    expect(find.text('Chưa có lần ghi nhận'), findsOneWidget);
  });

  testWidgets('Hằng ngày: thử lại đúng ngày khi lỗi', (tester) async {
    final source = _DailySource(failOnce: true);
    await pumpBook(tester, source: source, tab: HealthBookTab.daily);
    expect(find.text('Chưa tải được sức khỏe trong ngày'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(source.dates, [DateTime(2026, 11, 28), DateTime(2026, 11, 28)]);
    expect(find.text('09:15'), findsOneWidget);
  });

  testWidgets(
    'Kỳ cân đo: nhãn BMI nằm dưới dòng số đo, bên phải chỉ có mũi tên',
    (tester) async {
      await pumpBook(tester);
      final subtitle = find.text('15/07/2026 · 102,5 cm · 16,8 kg');
      await tester.scrollUntilVisible(subtitle, 200);
      final row = find.ancestor(
        of: subtitle,
        matching: find.byType(AppListRow),
      );
      final badge = find.descendant(
        of: row,
        matching: find.byType(AppStatusBadge),
      );
      expect(
        tester.getTopLeft(badge).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(subtitle).dy),
      );
    },
  );

  testWidgets('Kỳ cân đo: chạm để mở, chạm lần nữa để đóng', (tester) async {
    await pumpBook(tester);
    final april = find.text('Cân đo định kỳ tháng 4/2026');
    await tester.scrollUntilVisible(april, 200);
    await tester.pumpAndSettle();
    await tester.tap(april);
    await tester.pumpAndSettle();
    expect(note('Bé vừa khỏi ốm, ăn kém mấy hôm trước.'), findsOneWidget);

    await tester.tap(april);
    await tester.pumpAndSettle();
    expect(note('Bé vừa khỏi ốm'), findsNothing);
  });

  testWidgets('Đợt khám: danh sách đợt, chạm một đợt để mở chi tiết', (
    tester,
  ) async {
    final opened = await pumpBook(tester, tab: HealthBookTab.exams);
    expect(find.text('Đợt khám sức khỏe'), findsOneWidget);
    expect(find.text('18/09/2026 · BS. Nguyễn Thị Hằng'), findsOneWidget);
    expect(find.text('Cần theo dõi'), findsOneWidget);
    expect(find.text('Kết luận: Sâu răng'), findsOneWidget);
    expect(find.text('Không ghi nhận bất thường'), findsOneWidget);

    await tester.tap(find.text('Khám sức khỏe đầu năm học 2026-2027'));
    expect(opened, ['exam-2026']);
  });

  testWidgets('Kỳ cân đo: lối "Số đo khi khám" chuyển sang tab Đợt khám', (
    tester,
  ) async {
    await pumpBook(tester);
    final link = find.text('Số đo khi khám sức khỏe xem ở tab Đợt khám ›');
    await tester.scrollUntilVisible(link, 200);
    await tester.pumpAndSettle();
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(find.text('Khám sức khỏe đầu năm học 2026-2027'), findsOneWidget);
  });

  for (final tab in HealthBookTab.values) {
    testWidgets('AC-10: Sổ sức khỏe tab ${tab.name} chữ 2.0 không tràn', (
      tester,
    ) async {
      await pumpBook(tester, textScale: 2, tab: tab);
      expect(tester.takeException(), isNull);
    });
  }
}

class _DailySource extends FakeHealthBookSource {
  _DailySource({this.failOnce = false}) : super(delay: Duration.zero);

  final bool failOnce;
  final dates = <DateTime>[];

  @override
  Future<List<HealthDailyRecord>> loadDailyHealth(
    String childId,
    DateTime date,
  ) async {
    dates.add(date);
    if (failOnce && dates.length == 1) throw StateError('Lỗi kết nối kiểm thử');
    if (date != DateTime(2026, 11, 28)) return const [];
    return [
      HealthDailyRecord(
        recordedAt: DateTime(2026, 11, 28, 9, 15),
        temperature: 37.4,
        actions: const [HealthAction.monitor],
      ),
      HealthDailyRecord(
        recordedAt: DateTime(2026, 11, 28, 8, 30),
        temperature: 39.1,
        actions: const [HealthAction.referral],
        referral: const HealthReferral(
          place: 'Cơ sở y tế kiểm thử',
          time: '08:40',
          escort: 'Cô kiểm thử',
          escortPhone: '0900000000',
        ),
      ),
      const HealthDailyRecord(),
    ];
  }
}
