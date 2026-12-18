import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/widgets/app_segmented.dart';
import 'package:carenest_app/features/parent/my_child/data/fake_my_child_source.dart';
import 'package:carenest_app/features/parent/my_child/domain/my_child.dart';
import 'package:carenest_app/features/parent/my_child/domain/school_hours.dart';
import 'package:carenest_app/features/parent/my_child/presentation/screens/child_activities_screen.dart';

import '../../../helpers/pump_app.dart';

const _times = FakeMyChildSource.schoolTimes;

SchoolTimes _with({
  String? dropoffOpenFrom,
  String? morningCutoff,
  String? fullDayPickupFrom,
  String? pickupEnd,
}) => SchoolTimes(
  dropoffOpenFrom: dropoffOpenFrom ?? _times.dropoffOpenFrom,
  morningStart: _times.morningStart,
  morningCutoff: morningCutoff ?? _times.morningCutoff,
  morningEnd: _times.morningEnd,
  afternoonStart: _times.afternoonStart,
  latestAfternoonArrival: _times.latestAfternoonArrival,
  fullDayPickupFrom: fullDayPickupFrom ?? _times.fullDayPickupFrom,
  pickupStart: _times.pickupStart,
  pickupEnd: pickupEnd ?? _times.pickupEnd,
  afternoonEnd: _times.afternoonEnd,
);

class _HoursSource extends FakeMyChildSource {
  _HoursSource(this.hours, {this.failures = 0});

  final SchoolHours hours;
  int failures;

  @override
  Future<SchoolHours> loadSchoolHours() async {
    if (failures-- > 0) {
      throw ApiFailure(404, 'Chưa có năm học cho ngày này');
    }
    return hours;
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  double textScale = 1,
}) async {
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(MaterialApp(theme: buildLightTheme(), home: screen));
  await tester.pumpAndSettle();
}

Future<void> _openSchoolTab(
  WidgetTester tester,
  MyChildSource source, {
  double textScale = 1,
  void Function()? onRequestLeave,
}) => _pump(
  tester,
  ChildActivitiesScreen(
    childId: 'child-1',
    initialTab: ActivitiesTab.school,
    source: source,
    onRequestLeave: onRequestLeave,
  ),
  textScale: textScale,
);

void main() {
  group('SchoolTimes', () {
    test('mốc trong ngày xếp theo giờ, gộp mốc trùng giờ', () {
      expect(_times.milestones.map((m) => '${m.time} ${m.title}'), [
        '06:30 Trường mở cửa đón bé',
        '07:00 Bắt đầu buổi sáng',
        '08:30 Hết giờ nhận bé buổi sáng',
        '11:00 Kết thúc buổi sáng',
        '13:30 Bắt đầu buổi chiều',
        '14:00 Hết giờ nhận bé buổi chiều',
        '15:00 Bắt đầu trả bé',
        '17:00 Kết thúc buổi chiều và giờ trả bé',
      ]);
    });

    test('mốc tính đủ ngày, kết thúc trả bé khác giờ ⇒ hiện riêng', () {
      final titles = _with(
        fullDayPickupFrom: '14:45',
        pickupEnd: '16:45',
      ).milestones.map((m) => '${m.time} ${m.title}');

      expect(titles, contains('14:45 Từ giờ này bé được tính đủ ngày học'));
      expect(titles, contains('16:45 Kết thúc trả bé'));
      expect(titles, contains('17:00 Kết thúc buổi chiều'));
    });

    test('chỉ liệt kê giờ thay đổi', () {
      expect(
        _times.changesTo(
          _with(dropoffOpenFrom: '06:45', morningCutoff: '08:45'),
        ),
        [
          'Trường mở cửa đón bé: 06:30 đổi thành 06:45',
          'Hết giờ nhận bé buổi sáng: 08:30 đổi thành 08:45',
        ],
      );
      expect(_times.changesTo(_times), isEmpty);
    });
  });

  testWidgets(
    'mở màn ở tab Hoạt động của lớp, chuyển được sang giờ của trường',
    (tester) async {
      await _pump(tester, const ChildActivitiesScreen(childId: 'child-1'));
      expect(find.text('Lịch hoạt động'), findsOneWidget);
      expect(find.text('Hoạt động học'), findsOneWidget);

      await tester.tap(find.text('Giờ của trường'));
      await tester.pumpAndSettle();

      expect(find.text('Hoạt động học'), findsNothing);
      expect(find.bySemanticsLabel('Đưa bé đến: 06:30–08:30'), findsOneWidget);
      expect(find.bySemanticsLabel('Đón bé về: 15:00–17:00'), findsOneWidget);

      await tester.tap(find.text('Hoạt động của lớp'));
      await tester.pumpAndSettle();
      expect(find.text('Hoạt động học'), findsOneWidget);
    },
  );

  testWidgets('ngày áp dụng; không có lịch đổi giờ ⇒ không có khung báo', (
    tester,
  ) async {
    await _openSchoolTab(
      tester,
      _HoursSource(
        SchoolHours(times: _times, effectiveFrom: DateTime(2026, 12, 19)),
      ),
    );
    expect(find.text('Áp dụng từ 19/12/2026 cho toàn trường'), findsOneWidget);
    expect(find.textContaining('Trường đổi giờ từ'), findsNothing);
  });

  testWidgets('có lịch đổi giờ ⇒ nêu ngày và giờ thay đổi', (tester) async {
    await _openSchoolTab(
      tester,
      _HoursSource(
        SchoolHours(
          times: _times,
          upcoming: SchoolHoursChange(
            effectiveFrom: DateTime(2027, 1, 4),
            times: _with(dropoffOpenFrom: '06:45'),
          ),
        ),
      ),
    );
    expect(find.text('Trường đổi giờ từ Thứ Hai, 04/01/2027'), findsOneWidget);
    expect(
      find.text('Trường mở cửa đón bé: 06:30 đổi thành 06:45'),
      findsOneWidget,
    );
    // BE cũ hoặc trường chưa cài giờ: không có ngày áp dụng
    expect(find.text('Áp dụng cho toàn trường'), findsOneWidget);
  });

  testWidgets('tải lỗi ⇒ hiện câu của BE, thử lại được', (tester) async {
    await _openSchoolTab(
      tester,
      _HoursSource(const SchoolHours(times: _times), failures: 1),
    );
    expect(find.text('Chưa tải được giờ của trường'), findsOneWidget);
    expect(find.text('Chưa có năm học cho ngày này'), findsOneWidget);

    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Đưa bé đến: 06:30–08:30'), findsOneWidget);
  });

  testWidgets('nhắc giờ gửi đơn nghỉ và mở form xin nghỉ', (tester) async {
    var opened = 0;
    await _openSchoolTab(
      tester,
      const FakeMyChildSource(),
      onRequestLeave: () => opened++,
    );
    expect(
      find.text(
        'Gửi đơn trước 08:30. Nếu bé chỉ nghỉ buổi chiều, gửi trước 13:30.',
        skipOffstage: false,
      ),
      findsOneWidget,
    );
    final link = find.text('Xin nghỉ cho bé', skipOffstage: false);
    await tester.ensureVisible(link);
    await tester.pumpAndSettle();
    await tester.tap(link);
    expect(opened, 1);
  });

  testWidgets('chữ phóng 2.0 không tràn', (tester) async {
    await _openSchoolTab(
      tester,
      _HoursSource(
        SchoolHours(
          times: _times,
          effectiveFrom: DateTime(2026, 12, 19),
          upcoming: SchoolHoursChange(
            effectiveFrom: DateTime(2027, 1, 4),
            times: _with(dropoffOpenFrom: '06:45'),
          ),
        ),
      ),
      textScale: 2,
      onRequestLeave: () {},
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(AppSegmented<ActivitiesTab>), findsOneWidget);
  });
}
