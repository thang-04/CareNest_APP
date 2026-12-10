import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';
import 'package:carenest_app/features/shared/account/domain/account_profile.dart';
import 'package:carenest_app/features/shared/app_mode/app_mode.dart';
import 'package:carenest_app/features/teacher/attendance/data/live_attendance_source.dart';
import 'package:carenest_app/features/teacher/attendance/presentation/screens/attendance_screen.dart';
import 'package:carenest_app/features/teacher/school_year/presentation/selected_school_year.dart';
import 'package:carenest_app/features/teacher/teacher_home/data/fake_teacher_home_source.dart';
import 'package:carenest_app/features/teacher/teacher_home/data/live_teacher_home_source.dart';
import 'package:carenest_app/features/teacher/teacher_home/presentation/screens/teacher_home_screen.dart';
import 'package:carenest_app/routing/route_paths.dart';

import '../../../helpers/live_fakes.dart';
import '../../../helpers/pump_app.dart';

Future<void> pumpTeacherHome(
  WidgetTester tester, {
  FakeMode mode = FakeMode.data,
  double textScale = 1,
}) async {
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: Scaffold(
        body: TeacherHomeScreen(
          source: FakeTeacherHomeSource(mode: mode, delay: Duration.zero),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Trang chủ làm mới số điểm danh khi quay về sau khi lưu', (
    tester,
  ) async {
    usePhoneSize(tester);
    final today = DateTime(2026, 12, 2);
    Object? record;
    final api = ScriptedApi(FakeLiveSession(['TEACHER']), {
      'GET /accounts/me': (_) => {'fullName': 'Cô giáo'},
      'GET /attendance/classes': (_) => [
        {'id': 12, 'name': 'Mầm 3A', 'teaches': true},
      ],
      'GET /classes/12/attendance': (_) => {
        'className': 'Mầm 3A',
        'canRecord': true,
        'day': {'date': '2026-12-02', 'today': '2026-12-02', 'cutoff': '08:30'},
        'children': [
          {
            'child': {'id': 5, 'fullName': 'Bé thử'},
            'record': record,
          },
        ],
      },
      'PUT /classes/12/attendance': (body) {
        record = ((body as Map)['entries'] as List).single;
        return null;
      },
    });
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TeacherHomeScreen(source: LiveTeacherHomeSource(api)),
          ),
        ),
        GoRoute(
          path: RoutePaths.teacherAttendance,
          builder: (context, state) => AttendanceScreen(
            classId: '12',
            today: today,
            source: LiveAttendanceSource(api),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(theme: buildLightTheme(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    final initial = find.bySemanticsLabel('Điểm danh: 0/1');
    expect(initial, findsOneWidget);

    await tester.tap(initial);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Có mặt tất cả'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu và sang Sức khỏe đầu ngày'));
    await tester.pumpAndSettle();
    expect(api.calls, contains('PUT /classes/12/attendance'));

    router.pop();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Điểm danh: 1/1'), findsOneWidget);
    expect(find.text('1/1 trẻ · trước 08:30'), findsOneWidget);
    expect(initial, findsNothing);
  });

  testWidgets(
    'Trang chủ như phụ huynh (AUTH-03): lời chào, thẻ lớp, dải ô, hạn điểm danh',
    (tester) async {
      await pumpTeacherHome(tester);
      expect(find.text('Trần Thu Hà'), findsOneWidget);
      expect(find.text('Mầm 3A'), findsOneWidget);
      expect(find.text('28 bé'), findsOneWidget);
      expect(find.bySemanticsLabel('Điểm danh: 0/28'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Hoạt động: 08:00 Tạo hình'),
        findsOneWidget,
      );
      expect(find.text('Hạn điểm danh: 08:30 · còn 47 phút'), findsOneWidget);
    },
  );

  testWidgets(
    'Cần làm: Điểm danh → Sức khỏe → Trả trẻ; còn lại ở lưới Việc nhanh',
    (tester) async {
      await pumpTeacherHome(tester);
      expect(find.text('Cần làm'), findsWidgets);
      for (final title in ['Điểm danh', 'Sức khỏe', 'Trả trẻ']) {
        expect(
          find.bySemanticsLabel(RegExp('^${RegExp.escape(title)},')),
          findsOneWidget,
          reason: title,
        );
      }
      expect(find.textContaining('16:30'), findsNothing);
      await tester.scrollUntilVisible(find.text('Lịch hoạt động'), 300);
      expect(find.text('Việc nhanh'), findsOneWidget);
      for (final title in [
        'Đơn xin nghỉ của lớp',
        'Đánh giá trẻ',
        'Thực đơn',
        'Khen thưởng',
        'Lịch hoạt động',
      ]) {
        expect(find.bySemanticsLabel(title), findsOneWidget, reason: title);
      }
      expect(
        tester.getTopLeft(find.bySemanticsLabel('Lịch hoạt động')).dx,
        lessThan(tester.getTopLeft(find.bySemanticsLabel('Đánh giá trẻ')).dx),
      );
      expect(
        tester.getTopLeft(find.bySemanticsLabel('Khen thưởng')).dy,
        lessThan(
          tester.getTopLeft(find.bySemanticsLabel('Đơn xin nghỉ của lớp')).dy,
        ),
      );
    },
  );

  testWidgets('AC-7 (OBS-08): trang chủ không nhắc giáo án', (tester) async {
    await pumpTeacherHome(tester);
    expect(find.textContaining('iáo án'), findsNothing);
  });

  testWidgets('Không còn việc ⇒ trạng thái rỗng', (tester) async {
    await pumpTeacherHome(tester, mode: FakeMode.empty);
    expect(find.text('Không còn việc nào'), findsOneWidget);
    expect(find.bySemanticsLabel('Điểm danh: 28/28'), findsOneWidget);
    expect(find.text('Hạn điểm danh: 08:30 · còn 47 phút'), findsNothing);
  });

  testWidgets('Lỗi ⇒ Thử lại', (tester) async {
    await pumpTeacherHome(tester, mode: FakeMode.error);
    expect(find.text('Thử lại', skipOffstage: false), findsOneWidget);
  });

  testWidgets('AC-10: chữ lớn 2.0 ở 360×800 không tràn layout', (tester) async {
    await pumpTeacherHome(tester, textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Chọn năm học cũ ⇒ chỉ xem, không có Cần làm (AUTH-03)', (
    tester,
  ) async {
    addTearDown(SelectedSchoolYear.reset);
    await pumpTeacherHome(tester);
    expect(find.text('Năm học 2026–2027'), findsOneWidget);
    await tester.tap(find.text('Năm học 2026–2027'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Năm học 2025–2026').last);
    await tester.pumpAndSettle();
    expect(find.text('Nhà trẻ 2'), findsOneWidget);
    expect(find.text('Chỉ xem'), findsOneWidget);
    expect(find.text('Cần làm'), findsNothing);
    expect(find.text('Xem lại'), findsOneWidget);
    expect(find.bySemanticsLabel('Lịch hoạt động'), findsOneWidget);
  });

  testWidgets('GV kiêm phụ huynh ⇒ nút Phụ huynh chuyển chế độ (AUTH-21)', (
    tester,
  ) async {
    var switched = false;
    usePhoneSize(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Scaffold(
          body: TeacherHomeScreen(
            source: FakeTeacherHomeSource(delay: Duration.zero),
            onSwitchToParent: () => switched = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Phụ huynh'));
    expect(switched, isTrue);
  });

  test('AppMode: GV kiêm phụ huynh mặc định chế độ GV, giữ chế độ đã chọn', () {
    addTearDown(AppMode.reset);
    final roles = AppMode.appRolesOf(['PARENT', 'TEACHER'], [1]);
    expect(AppMode.resolve(roles), AppRole.teacher);
    expect(AppMode.dualRole.value, isTrue);
    AppMode.active.value = AppRole.parent;
    expect(AppMode.resolve(roles), AppRole.parent);
    // Không còn con đang học ⇒ chỉ vai GV
    expect(AppMode.appRolesOf(['PARENT', 'TEACHER'], []), [AppRole.teacher]);
  });
}
