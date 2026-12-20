import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/mobile_dev_clock_control.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/screens/parent_home_screen.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/selected_child.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/widgets/parent_home_cards.dart';
import 'package:carenest_app/features/parent/school_year/data/fake_child_school_year_source.dart';
import 'package:carenest_app/features/parent/school_year/domain/child_school_year.dart';
import 'package:carenest_app/features/parent/school_year/presentation/parent_selected_year.dart';

import '../../../helpers/pump_app.dart';

/// Nguồn giả với danh sách con tuỳ chọn (1, 2 hoặc 3 bé) để kiểm phần "ló ra".
class _ChildrenSource implements ParentHomeSource {
  _ChildrenSource(this.children);

  final List<ChildSummary> children;
  final _base = FakeParentHomeSource(delay: Duration.zero);

  @override
  Future<List<ChildSummary>> loadChildren() async => children;

  @override
  Future<ParentToday> loadToday(String childId) async {
    final today = await _base.loadToday(FakeParentHomeSource.children[0].id);
    final child = children.firstWhere((item) => item.id == childId);
    return ParentToday(
      greetingName: today.greetingName,
      date: today.date,
      child: child,
      attendance: today.attendance,
      arrivedAt: today.arrivedAt,
      unreadNotifications: today.unreadNotifications,
      menuPublished: today.menuPublished,
      activityTitle: today.activityTitle,
    );
  }
}

/// Hôm nay cố định (phiên thật): bé chỉ có tên, lớp — BE chưa trả điểm trường, tuổi, GV.
class _TodaySource implements ParentHomeSource {
  _TodaySource({
    this.attendance = ParentAttendanceStatus.notRecorded,
    this.absentPart,
    this.afternoonNoticeSent = false,
  });

  final ParentAttendanceStatus attendance;
  final AbsentPart? absentPart;
  final bool afternoonNoticeSent;

  static const child = ChildSummary(
    id: 'c-1',
    fullName: 'Trần Bảo Ngọc',
    shortName: 'Bảo Ngọc',
    className: 'Mẫu giáo 3A',
  );

  @override
  Future<List<ChildSummary>> loadChildren() async => const [child];

  @override
  Future<ParentToday> loadToday(String childId) async => ParentToday(
    greetingName: 'Phụ huynh',
    date: DateTime(2026, 11, 25),
    child: child,
    attendance: attendance,
    absentPart: absentPart,
    afternoonNoticeSent: afternoonNoticeSent,
    unreadNotifications: 0,
  );
}

/// Hôm nay bị BE từ chối (403): con không còn thuộc tài khoản.
class _ClockTodaySource extends _TodaySource {
  _ClockTodaySource(this.clock);

  final MobileDevClock clock;

  @override
  Future<ParentToday> loadToday(String childId) => _TodaySource(
    attendance: clock.active
        ? ParentAttendanceStatus.notRecorded
        : ParentAttendanceStatus.noSchool,
  ).loadToday(childId);
}

class _ForbiddenTodaySource extends _TodaySource {
  @override
  Future<ParentToday> loadToday(String childId) => Future.error(
    ApiFailure(403, 'Bạn chỉ xem được thông tin của con mình', 4108),
  );
}

/// Năm học cố định; null ⇒ BE lỗi.
class _Years implements ChildSchoolYearSource {
  const _Years(this.years);

  final List<ChildSchoolYear>? years;

  @override
  Future<List<ChildSchoolYear>> loadYears(String childId) async =>
      years ?? (throw ApiFailure(500, 'Lỗi máy chủ'));
}

const _thirdChild = ChildSummary(
  id: 'child-3',
  fullName: 'Nguyễn Gia Khang',
  shortName: 'Gia Khang',
  className: 'Nhà trẻ 1B',
  campusName: 'Cơ sở chính – Thượng Hồng',
  ageLabel: '2 tuổi',
  homeroomTeacher: 'Cô Lan',
);

Future<void> pumpParentHome(
  WidgetTester tester,
  FakeMode mode, {
  double textScale = 1,
  ParentHomeSource? source,
  bool live = false,
  VoidCallback? onSwitchToTeacher,
  ChildSchoolYearSource yearSource = const FakeChildSchoolYearSource(),
}) async {
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: Scaffold(
        body: ParentHomeScreen(
          source:
              source ?? FakeParentHomeSource(mode: mode, delay: Duration.zero),
          yearSource: yearSource,
          live: live,
          onSwitchToTeacher: onSwitchToTeacher,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SelectedChild.reset();
    ParentSelectedYear.reset();
  });

  testWidgets('parentHome_pastYear_switchesToReview', (tester) async {
    final opened = <Uri>[];
    usePhoneSize(tester);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: ParentHomeScreen(
              source: FakeParentHomeSource(delay: Duration.zero),
            ),
          ),
        ),
        GoRoute(
          path: '/parent/:page',
          builder: (_, state) {
            opened.add(state.uri);
            return const SizedBox();
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
    );
    await tester.pumpAndSettle();

    // Năm đang chạy: giữ trang hôm nay
    expect(find.text('Năm học 2026–2027'), findsOneWidget);
    expect(find.text('Việc nhanh'), findsOneWidget);

    await tester.tap(find.text('Năm học 2026–2027'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Năm học 2025–2026'));
    await tester.pumpAndSettle();

    expect(find.text('Chỉ xem'), findsOneWidget);
    expect(find.text('Lớp Nhà trẻ 2'), findsOneWidget);
    expect(find.text('Xem lại'), findsOneWidget);
    // Không lẫn dữ liệu hôm nay, không xin nghỉ cho năm đã đóng (AUTH-03)
    expect(find.text('Việc nhanh'), findsNothing);
    expect(find.text('Điểm danh'), findsNothing);
    expect(find.text('Xin nghỉ cho bé'), findsNothing);
    expect(find.text('Thực đơn tuần'), findsNothing);
    for (final label in [
      'Điểm danh & bữa ăn',
      'Đơn xin nghỉ',
      'Sức khỏe',
      'Đánh giá',
      'Khen thưởng',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

    // 31/05/2026 là Chủ nhật ⇒ mở thứ Sáu 29/05
    await tester.ensureVisible(find.text('Lịch hoạt động'));
    await tester.tap(find.text('Lịch hoạt động'));
    await tester.pumpAndSettle();
    expect(opened.single.path, '/parent/activities');
    expect(opened.single.queryParameters, {
      'child': 'child-1',
      'date': '2026-05-29',
    });
  });

  testWidgets('parentHome_plannedYear_tellsWhenItStarts', (tester) async {
    await pumpParentHome(
      tester,
      FakeMode.data,
      yearSource: _Years([
        ChildSchoolYear(
          id: 'sy-2027',
          label: '2027–2028',
          startDate: DateTime(2027, 9, 1),
          endDate: DateTime(2028, 5, 31),
          status: ChildSchoolYearStatus.planned,
          className: 'Mầm 1',
        ),
      ]),
    );
    expect(find.text('Năm học chưa bắt đầu'), findsOneWidget);
    expect(find.textContaining('01/09/2027'), findsOneWidget);
    expect(find.text('Việc nhanh'), findsNothing);
  });

  testWidgets('parentHome_yearsFail_keepsToday', (tester) async {
    await pumpParentHome(tester, FakeMode.data, yearSource: const _Years(null));
    expect(find.textContaining('Năm học'), findsNothing);
    expect(find.text('Việc nhanh'), findsOneWidget);
  });

  testWidgets('Hộp DEV áp dụng được và tắt được giờ giả lập', (tester) async {
    final clock = MobileDevClock(realNow: () => DateTime.utc(2026, 11, 30, 1));
    addTearDown(clock.dispose);
    await pumpWithTheme(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () => showMobileDevClock(context, clock),
          child: const Text('DEV'),
        ),
      ),
    );
    await tester.tap(find.text('DEV'));
    await tester.pumpAndSettle();
    expect(find.text('Ngày 30/11/2026'), findsOneWidget);
    await tester.tap(find.text('Áp dụng'));
    await tester.pumpAndSettle();
    expect(clock.requestTime, '2026-11-30T01:00:00.000Z');
    await tester.tap(find.text('DEV'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Về giờ thật'));
    await tester.pumpAndSettle();
    expect(clock.active, isFalse);
  });

  testWidgets('Trang chủ tải lại sau khi áp dụng và tắt giờ giả lập', (
    tester,
  ) async {
    final clock = MobileDevClock();
    addTearDown(clock.dispose);
    await pumpWithTheme(
      tester,
      ParentHomeScreen(
        source: _ClockTodaySource(clock),
        live: true,
        devClock: clock,
      ),
    );
    await tester.pumpAndSettle();
    final noSchool = find.bySemanticsLabel('Điểm danh: Không phải ngày học');
    expect(noSchool, findsOneWidget);
    clock.simulate(DateTime(2026, 11, 30), hour: 8, minute: 0);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Điểm danh: Chưa điểm danh'), findsOneWidget);
    clock.reset();
    await tester.pumpAndSettle();
    expect(noSchool, findsOneWidget);
  });

  testWidgets(
    'Nút "Giáo viên" chỉ khi kiêm GV, chạm ⇒ chuyển chế độ (AUTH-21)',
    (tester) async {
      await pumpParentHome(tester, FakeMode.data);
      expect(find.text('Giáo viên'), findsNothing);

      var switched = false;
      await pumpParentHome(
        tester,
        FakeMode.data,
        onSwitchToTeacher: () => switched = true,
      );
      await tester.tap(find.text('Giáo viên'));
      expect(switched, isTrue);
    },
  );

  testWidgets('Bố cục H (PAR-01): lời chào → thẻ bé → Việc nhanh', (
    tester,
  ) async {
    await pumpParentHome(tester, FakeMode.data);
    expect(find.text('Chị Nguyễn Thu Lan'), findsOneWidget);
    expect(find.text('Minh Anh'), findsOneWidget);
    expect(find.text('Mầm 3A · 4 tuổi'), findsOneWidget);
    expect(find.text('Có mặt'), findsOneWidget);
    expect(find.bySemanticsLabel('Điểm danh: 07:42'), findsOneWidget);
    expect(find.bySemanticsLabel('Thực đơn: Đã công bố'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Hoạt động: Tô màu chiếc lá mùa thu'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Thông báo, 2 chưa đọc'), findsOneWidget);

    double top(Finder finder) => tester.getTopLeft(finder).dy;
    expect(
      top(find.text('Chị Nguyễn Thu Lan')),
      lessThan(top(find.text('Minh Anh'))),
    );
    await tester.scrollUntilVisible(find.text('Sức khỏe'), 200);
    expect(top(find.text('Minh Anh')), lessThan(top(find.text('Việc nhanh'))));
    for (final label in [
      'Xin nghỉ cho bé',
      'Lịch hoạt động',
      'Thực đơn tuần',
      'Sức khỏe',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    // Hàng cuối: Đánh giá và Khen thưởng mở trang riêng (user 18/11)
    await tester.scrollUntilVisible(find.text('Khen thưởng'), 200);
    expect(find.text('Đánh giá'), findsOneWidget);
  });

  testWidgets('Hai bé (AUTH-04): chạm phần ló để đổi sang bé kia', (
    tester,
  ) async {
    await pumpParentHome(tester, FakeMode.data);
    expect(find.text('Bảo Ngọc · Lá 1'), findsOneWidget);
    await tester.tap(find.text('Bảo Ngọc · Lá 1'));
    await tester.pumpAndSettle();
    expect(SelectedChild.notifier.value, 'child-2');
    expect(find.text('Bảo Ngọc'), findsOneWidget);
    expect(find.text('Minh Anh · Mầm 3A'), findsOneWidget);
  });

  testWidgets('Ba bé: phần ló ghi "+2 bé khác" và mở sheet chọn bé', (
    tester,
  ) async {
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _ChildrenSource([...FakeParentHomeSource.children, _thirdChild]),
    );
    expect(find.text('+2 bé khác'), findsOneWidget);
    await tester.tap(find.text('+2 bé khác'));
    await tester.pumpAndSettle();
    expect(find.text('Chọn bé'), findsOneWidget);
    await tester.tap(find.text('Nguyễn Gia Khang'));
    await tester.pumpAndSettle();
    expect(SelectedChild.notifier.value, 'child-3');
    expect(find.text('Gia Khang'), findsOneWidget);
  });

  testWidgets('Một bé: không có phần ló', (tester) async {
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _ChildrenSource([FakeParentHomeSource.children.first]),
    );
    expect(find.byType(OtherChildrenPeek), findsNothing);
    expect(find.text('Minh Anh'), findsOneWidget);
  });

  testWidgets('Dữ liệu rỗng ⇒ Chưa điểm danh, thực đơn chưa công bố', (
    tester,
  ) async {
    await pumpParentHome(tester, FakeMode.empty);
    expect(find.bySemanticsLabel('Điểm danh: Chưa điểm danh'), findsOneWidget);
    expect(find.bySemanticsLabel('Thực đơn: Chưa công bố'), findsOneWidget);
    expect(find.bySemanticsLabel('Hoạt động: Chưa có'), findsOneWidget);
  });

  testWidgets('parentHome_noSchool_showsLabel', (tester) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _TodaySource(attendance: ParentAttendanceStatus.noSchool),
    );
    expect(
      find.bySemanticsLabel('Điểm danh: Không phải ngày học'),
      findsOneWidget,
    );
  });

  testWidgets('parentHome_live_hidesCampusAndAge', (tester) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _TodaySource(),
      live: true,
    );
    // BE chưa trả tuổi ⇒ chỉ tên lớp, không có " · " thừa
    expect(find.text('Mẫu giáo 3A'), findsOneWidget);
  });

  testWidgets('parentHome_live_menuStatus_activityOpens', (tester) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _TodaySource(),
      live: true,
    );
    // Thực đơn theo cờ BE (PAR-14), không còn "Sắp có"; hoạt động mời mở màn
    expect(find.bySemanticsLabel('Thực đơn: Sắp có'), findsNothing);
    expect(find.bySemanticsLabel('Hoạt động: Xem'), findsOneWidget);
  });

  testWidgets('parentHome_halfDay_showsAbsentPart', (tester) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _TodaySource(
        attendance: ParentAttendanceStatus.present,
        absentPart: AbsentPart.morning,
      ),
    );
    expect(find.text('Nghỉ buổi sáng theo đơn'), findsOneWidget);
  });

  testWidgets('parentHome_noticeOnlyAfternoon_showsLine (ATT-05b)', (
    tester,
  ) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _TodaySource(
        attendance: ParentAttendanceStatus.present,
        afternoonNoticeSent: true,
      ),
    );
    expect(find.text('Đã báo cô nghỉ buổi chiều'), findsOneWidget);
  });

  testWidgets('parentHome_403_showsBeReason', (tester) async {
    SelectedChild.notifier.value = 'c-1';
    await pumpParentHome(
      tester,
      FakeMode.data,
      source: _ForbiddenTodaySource(),
    );
    expect(
      find.text('Bạn chỉ xem được thông tin của con mình'),
      findsOneWidget,
    );
  });

  testWidgets('Lỗi tải ⇒ trạng thái lỗi có Thử lại', (tester) async {
    await pumpParentHome(tester, FakeMode.error);
    expect(find.text('Thử lại'), findsOneWidget);
  });

  testWidgets('Đang tải ⇒ khung chờ', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(body: ParentHomeScreen(source: FakeParentHomeSource())),
      ),
    );
    expect(find.byType(AppSkeletonCard), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('AC-5: khổ 320 xếp dọc ba ô hôm nay, không tràn', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: ParentHomeScreen(
            source: FakeParentHomeSource(delay: Duration.zero),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    double top(String label) =>
        tester.getTopLeft(find.bySemanticsLabel(RegExp('^$label:'))).dy;
    expect(top('Điểm danh'), lessThan(top('Thực đơn')));
  });

  testWidgets('AC-5: chữ lớn 2.0 ở 360×800 không tràn layout', (tester) async {
    await pumpParentHome(tester, FakeMode.data, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
