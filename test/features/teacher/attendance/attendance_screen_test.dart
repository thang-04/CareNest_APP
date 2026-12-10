import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_filter_chip.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';
import 'package:carenest_app/features/teacher/attendance/data/fake_attendance_source.dart';
import 'package:carenest_app/features/teacher/attendance/domain/attendance.dart';
import 'package:carenest_app/features/teacher/attendance/presentation/screens/attendance_screen.dart';
import 'package:carenest_app/features/teacher/shared/class_option.dart';

import '../../../helpers/pump_app.dart';

Future<void> pumpAttendance(
  WidgetTester tester, {
  FakeMode mode = FakeMode.data,
  bool failSave = false,
  bool locked = false,
  double textScale = 1,
  VoidCallback? onSaved,
  void Function(String, DateTime)? onOpenHealth,
  FakeAttendanceSource? source,
  List<ClassOption> classes = const [],
}) async {
  usePhoneSize(tester, textScale: textScale);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: AttendanceScreen(
        classId: FakeAttendanceSource.classId,
        classes: classes,
        today: FakeParentHomeSource.today,
        source:
            source ??
            FakeAttendanceSource(
              mode: mode,
              failSave: failSave,
              locked: locked,
              delay: Duration.zero,
            ),
        onSaved: onSaved,
        onOpenHealth: onOpenHealth,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

String countOf(String label) => find
    .bySemanticsLabel(RegExp('^$label: '))
    .evaluate()
    .single
    .renderObject!
    .debugSemantics!
    .label
    .split(': ')
    .last;

/// Cuộn tới nút theo nhãn đọc màn hình rồi bấm (danh sách dựng lười).
Future<void> tapLabel(WidgetTester tester, String label) async {
  final finder = find.bySemanticsLabel(RegExp('^${RegExp.escape(label)}'));
  await tester.scrollUntilVisible(
    finder,
    150,
    scrollable: find.byType(Scrollable).first,
  );
  // Đưa dòng ra giữa màn để không nằm dưới thanh nút đáy
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

/// Về đầu danh sách để đọc các ô đếm.
Future<void> scrollToTop(WidgetTester tester) async {
  await tester.drag(find.byType(Scrollable).first, const Offset(0, 5000));
  await tester.pumpAndSettle();
}

Future<void> pickDay(WidgetTester tester, int day) async {
  await scrollToTop(tester);
  await tester.tap(find.text('Hôm nay'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('$day'));
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

Future<void> markAllPresent(WidgetTester tester) async {
  await tester.tap(find.text('Có mặt tất cả'));
  await tester.pumpAndSettle();
}

const saveLabel = 'Lưu và sang Sức khỏe đầu ngày';
const saveMealsLabel = 'Lưu điểm danh và suất ăn';

Future<void> saveSheet(WidgetTester tester) async {
  await tester.tap(find.text(saveLabel));
  await tester.pumpAndSettle();
}

class _HalfDaySource extends FakeAttendanceSource {
  _HalfDaySource({
    this.afterCutoff = false,
    this.reopened = false,
    this.failCorrection = false,
  }) : super(delay: Duration.zero);

  final bool afterCutoff;
  final bool reopened;
  final bool failCorrection;
  String? clockTime;
  var arrived = false;
  var corrected = false;
  KidAttendance? mealCorrection;

  @override
  Future<AttendanceSheet> loadSheet(String classId, {DateTime? date}) async {
    final today = FakeParentHomeSource.today;
    return AttendanceSheet(
      classSummary: ClassSummary(
        id: classId,
        name: 'Lớp test',
        campusName: '',
        childCount: 2,
      ),
      date: date ?? today,
      today: today,
      baseLocked: afterCutoff,
      locked: afterCutoff && !reopened,
      reopened: reopened,
      now: clockTime ?? (afterCutoff ? '13:35' : '08:15'),
      afternoonStart: '13:30',
      latestAfternoonArrival: '14:00',
      mealSessions: const [MealSession.lunch, MealSession.afternoon],
      kids: [
        KidAttendance(
          childId: '1',
          fullName: 'Bé nghỉ chiều',
          status: AttendanceStatus.notRecorded,
          leave: LeaveNotice(
            fromDate: today,
            toDate: today,
            part: DayPartCode.afternoon,
            eats: false,
            eatsMeals: const [MealSession.lunch],
          ),
        ),
        if (reopened)
          mealCorrection ??
              KidAttendance(
                childId: '2',
                fullName: 'Bé sửa điểm danh',
                status: AttendanceStatus.present,
                absentPart: corrected ? null : DayPartCode.morning,
                absentPartUnexcused: !corrected,
                meals: const {MealSession.afternoon: true},
              )
        else
          KidAttendance(
            childId: '2',
            fullName: 'Bé nghỉ sáng',
            status: arrived
                ? AttendanceStatus.present
                : AttendanceStatus.excused,
            absentPart: DayPartCode.morning,
            leave: LeaveNotice(
              fromDate: today,
              toDate: today,
              part: DayPartCode.morning,
              eats: true,
              eatsMeals: const [MealSession.afternoon],
            ),
            meals: const {MealSession.afternoon: true},
          ),
      ],
    );
  }

  @override
  Future<void> markArrived(
    String classId,
    DateTime date,
    String childId,
  ) async {
    expect(childId, '2');
    arrived = true;
  }

  @override
  Future<void> correctFullDay(
    String classId,
    DateTime date,
    String childId,
  ) async {
    expect(childId, '2');
    corrected = true;
  }

  @override
  Future<void> correctMeals(
    String classId,
    DateTime date,
    KidAttendance kid,
  ) async {
    if (failCorrection) throw ApiFailure(409, 'Suất ăn đã xác nhận');
    mealCorrection = kid;
  }
}

Future<void> tapVisibleText(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.scrollUntilVisible(
    target,
    140,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final bulk in [false, true]) {
    testWidgets(
      'Điểm danh ${bulk ? 'cả lớp' : 'từng trẻ'} giữ lựa chọn không ăn của phụ huynh',
      (tester) async {
        final source = _HalfDaySource();
        await pumpAttendance(tester, source: source);
        if (bulk) {
          await markAllPresent(tester);
        } else {
          await tapLabel(tester, 'Bé nghỉ chiều: có mặt');
        }
        await saveSheet(tester);
        final row = source.lastSaved!.single;
        expect(row.status, AttendanceStatus.present);
        expect(row.meals, {MealSession.lunch: false});
      },
    );
  }

  testWidgets('Trước giờ chốt có thể tắt suất xế mà vẫn giữ nghỉ sáng', (
    tester,
  ) async {
    final source = _HalfDaySource();
    await pumpAttendance(tester, source: source);
    await tester.tap(find.textContaining('Tham gia ăn ('));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('meal-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(saveMealsLabel));
    await tester.pumpAndSettle();
    final saved = source.lastSaved!.single;
    expect(saved.status, AttendanceStatus.excused);
    expect(saved.meals, {MealSession.afternoon: false});
  });

  testWidgets('Tự mở và khóa nhận trẻ khi đi qua mốc của trường', (
    tester,
  ) async {
    final source = _HalfDaySource(afterCutoff: true)..clockTime = '13:29';
    await pumpAttendance(tester, source: source);
    expect(find.text('Đã đến'), findsNothing);
    source.clockTime = '13:30';
    await tester.pump(const Duration(minutes: 1));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Đã đến'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Đã đến'), findsOneWidget);
    source.clockTime = '14:00';
    await tester.pump(const Duration(minutes: 30));
    await tester.pumpAndSettle();
    expect(find.text('Đã đến'), findsNothing);
  });
  testWidgets('Đã đến mở trong khung chiều dù sổ đã khóa và không đổi suất', (
    tester,
  ) async {
    final source = _HalfDaySource(afterCutoff: true);
    await pumpAttendance(tester, source: source);
    expect(find.text(saveLabel), findsNothing);
    await tapVisibleText(tester, 'Đã đến');
    expect(source.arrived, isTrue);
    expect(source.lastSaved, isNull);
    await scrollToTop(tester);
    expect(countOf('Có mặt'), '1');
  });

  testWidgets('Mở lại cho sửa có mặt cả ngày và từng bữa theo bản hiện tại', (
    tester,
  ) async {
    final source = _HalfDaySource(afterCutoff: true, reopened: true);
    await pumpAttendance(tester, source: source);
    await tapVisibleText(tester, 'Có mặt cả ngày');
    expect(source.corrected, isTrue);
    await tapVisibleText(tester, 'Sửa bữa ăn');
    expect(find.text('Trưa'), findsOneWidget);
    await tester.tap(find.text('Trưa'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Xong · '));
    await tester.pumpAndSettle();
    expect(source.mealCorrection?.meals, {
      MealSession.lunch: true,
      MealSession.afternoon: true,
    });
    expect(source.lastSaved, isNull);
  });

  testWidgets('Sửa suất đã xác nhận hiển thị lỗi BE', (tester) async {
    final source = _HalfDaySource(
      afterCutoff: true,
      reopened: true,
      failCorrection: true,
    );
    await pumpAttendance(tester, source: source);
    await tapVisibleText(tester, 'Sửa bữa ăn');
    expect(find.text('Trưa'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('meal-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Xong · '));
    await tester.pumpAndSettle();
    await scrollToTop(tester);
    expect(find.text('Suất ăn đã xác nhận'), findsOneWidget);
    expect(source.mealCorrection, isNull);
  });

  testWidgets('Đổi ngày cần xác nhận khi còn bản nháp', (tester) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    await pumpAttendance(tester, source: source);
    await markAllPresent(tester);
    await pickDay(tester, 11);
    expect(find.text('Đổi ngày điểm danh?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();
    expect(source.lastRequestedDate, isNull);
    expect(countOf('Có mặt'), '25');
    await pickDay(tester, 11);
    await tester.tap(find.text('Đổi ngày'));
    await tester.pumpAndSettle();
    expect(source.lastRequestedDate, DateTime(2026, 10, 11));
  });

  testWidgets(
    'đầu ngày: chưa điểm danh; trẻ có đơn nghỉ là Có phép do BE ghi',
    (tester) async {
      await pumpAttendance(tester);
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(find.text('Khóa lúc 08:30'), findsOneWidget);
      expect(countOf('Có mặt'), '0');
      expect(countOf('Có phép'), '3');
      expect(countOf('Không phép'), '0');
      expect(countOf('Chưa ĐD'), '25');
      expect(find.text(saveLabel), findsOneWidget);
    },
  );

  testWidgets('Có mặt tất cả chỉ áp cho trẻ chưa điểm danh', (tester) async {
    await pumpAttendance(tester);
    await tapLabel(tester, 'Nguyễn Minh Anh: vắng');
    await scrollToTop(tester);
    expect(countOf('Không phép'), '1');
    await markAllPresent(tester);
    expect(countOf('Có mặt'), '24');
    expect(countOf('Không phép'), '1');
    expect(countOf('Có phép'), '3');
    expect(countOf('Chưa ĐD'), '0');
  });

  testWidgets('đơn nghỉ: thẻ trên dòng mở thông tin báo nghỉ', (tester) async {
    await pumpAttendance(tester);
    final row = find.byKey(const ValueKey('k-03'));
    await tester.scrollUntilVisible(
      row,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(row), alignment: 0.5);
    await tester.pumpAndSettle();
    final tag = find.descendant(
      of: row,
      matching: find.text('Vắng có phép · Phụ huynh báo nghỉ'),
    );
    await tester.tap(tag);
    await tester.pumpAndSettle();
    expect(find.text('Thông tin báo nghỉ'), findsOneWidget);
    expect(find.text('Ốm'), findsOneWidget);
  });

  testWidgets('Tham gia ăn: tắt bữa từng trẻ; trẻ không báo ăn không có bữa', (
    tester,
  ) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    var openedHealth = false;
    await pumpAttendance(
      tester,
      source: source,
      onOpenHealth: (_, _) => openedHealth = true,
    );
    await markAllPresent(tester);
    await tester.tap(find.textContaining('Tham gia ăn ('));
    await tester.pumpAndSettle();
    expect(find.text('Trẻ tham gia ăn'), findsOneWidget);
    expect(find.textContaining('trẻ có ăn'), findsWidgets);
    expect(
      find.text(
        'Trẻ có mặt được chọn ăn mặc định. Tắt công tắc nếu hôm nay trẻ không ăn tại trường.',
      ),
      findsNothing,
    );
    final card = find.ancestor(
      of: find.byKey(const ValueKey('meal-child-1')),
      matching: find.byType(Column),
    );
    await tester.tap(
      find.descendant(of: card.first, matching: find.text('Xế')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(saveMealsLabel));
    await tester.pumpAndSettle();
    final saved = source.lastSaved!;
    final minhAnh = saved.firstWhere((k) => k.childId == 'child-1');
    expect(minhAnh.meals[MealSession.afternoon], isFalse);
    expect(minhAnh.meals[MealSession.morning], isTrue);
    expect(minhAnh.meals[MealSession.lunch], isTrue);
    expect(openedHealth, isFalse);
    final noMeal = saved.firstWhere((k) => k.childId == 'k-06');
    expect(noMeal.meals, isEmpty);
    expect(saved.any((k) => k.childId == 'k-03'), isFalse);
  });

  testWidgets('Trả sớm vẫn hiển thị bữa xế đã lưu trước giờ chốt', (
    tester,
  ) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    final kid = FakeAttendanceSource.kids.firstWhere(
      (k) => k.childId == 'child-1',
    );
    final attendance = kid.copyWith(
      status: AttendanceStatus.present,
      absence: (DayPartCode.afternoon, false),
      meals: {for (final session in MealSession.values) session: true},
    );
    await tester.runAsync(
      () => source.save(
        FakeAttendanceSource.classId,
        FakeParentHomeSource.today,
        [attendance],
      ),
    );
    await pumpAttendance(tester, source: source);
    await tester.tap(find.textContaining('Tham gia ăn ('));
    await tester.pumpAndSettle();

    final afternoon = find.widgetWithText(AppFilterChip, 'Xế');
    expect(afternoon, findsOneWidget);
    expect(tester.widget<AppFilterChip>(afternoon).selected, isTrue);
    await tester.tap(afternoon);
    await tester.tap(find.text(saveMealsLabel));
    await tester.pumpAndSettle();

    final saved = source.lastSaved!.single;
    expect(saved.absentPart, DayPartCode.afternoon);
    expect(saved.meals, {
      MealSession.morning: true,
      MealSession.lunch: true,
      MealSession.afternoon: false,
    });
  });

  testWidgets('chỉ gửi trẻ có thay đổi; lưu xong hiện thông báo', (
    tester,
  ) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    var saved = 0;
    await pumpAttendance(tester, source: source, onSaved: () => saved++);
    await tapLabel(tester, 'Nguyễn Minh Anh: có mặt');
    await tapLabel(tester, 'Lê Hoàng Nam: vắng');
    await saveSheet(tester);
    await scrollToTop(tester);
    expect(source.lastSaved!.map((k) => k.childId), ['child-1', 'k-02']);
    expect(find.text('Đã lưu điểm danh và suất ăn.'), findsOneWidget);
    expect(saved, 1);
  });

  testWidgets('đã khóa ⇒ chỉ xem, không có nút lưu', (tester) async {
    await pumpAttendance(tester, locked: true);
    expect(find.text('Đã khóa'), findsOneWidget);
    expect(find.text(saveLabel), findsNothing);
    final all = tester.widget<AppButton>(
      find.widgetWithText(AppButton, 'Có mặt tất cả'),
    );
    expect(all.onPressed, isNull);
    await tapLabel(tester, 'Nguyễn Minh Anh: có mặt');
    await scrollToTop(tester);
    expect(countOf('Có mặt'), '0');
  });

  testWidgets('lớp xem lịch sử (readOnly) ⇒ không sửa được', (tester) async {
    await pumpAttendance(
      tester,
      classes: const [
        ClassOption(
          id: FakeAttendanceSource.classId,
          name: 'Mầm 3A',
          readOnly: true,
        ),
      ],
    );
    expect(find.text('Đang xem lịch sử, không sửa được'), findsOneWidget);
    expect(find.text(saveLabel), findsNothing);
    await tapLabel(tester, 'Nguyễn Minh Anh: có mặt');
    await scrollToTop(tester);
    expect(countOf('Có mặt'), '0');
  });

  testWidgets('ngày khác hôm nay ⇒ tải theo ngày, chỉ xem', (tester) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    await pumpAttendance(tester, source: source);
    await pickDay(tester, 11);
    expect(source.lastRequestedDate, DateTime(2026, 10, 11));
    expect(find.text('Đang xem lịch sử, không sửa được'), findsOneWidget);
    expect(find.text('Đã khóa'), findsOneWidget);
    expect(find.text(saveLabel), findsNothing);
    expect(countOf('Chưa ĐD'), '0');
  });

  testWidgets('Lưu lỗi ⇒ banner, giữ nguyên lựa chọn, nút Lưu lại', (
    tester,
  ) async {
    var saved = false;
    await pumpAttendance(tester, failSave: true, onSaved: () => saved = true);
    await tapLabel(tester, 'Nguyễn Minh Anh: vắng');
    await saveSheet(tester);
    await scrollToTop(tester);
    expect(find.text('Chưa lưu được điểm danh'), findsOneWidget);
    expect(find.text('Lưu lại'), findsOneWidget);
    expect(countOf('Không phép'), '1');
    expect(saved, isFalse);
  });

  testWidgets('AC-5 (NUT-01): không hiện số suất ăn do APP tính', (
    tester,
  ) async {
    await pumpAttendance(tester);
    expect(find.textContaining('suất'), findsNothing);
  });

  testWidgets('số suất lấy từ BE, không đổi theo lựa chọn chưa lưu', (
    tester,
  ) async {
    final source = FakeAttendanceSource(delay: Duration.zero)
      ..mealCounts = const [
        ClassMealCount(
          session: MealSession.lunch,
          servings: 21,
          status: MealCountStatus.pending,
        ),
      ];
    await pumpAttendance(tester, source: source);
    expect(find.text('Suất ăn của lớp'), findsOneWidget);
    expect(find.text('Trưa: 21 suất'), findsOneWidget);
    expect(find.text('Chờ xác nhận'), findsOneWidget);
    await markAllPresent(tester);
    expect(find.text('Trưa: 21 suất'), findsOneWidget);
    expect(find.text('Theo điểm danh đã lưu'), findsOneWidget);
  });

  testWidgets('lưu xong tải lại số suất từ BE', (tester) async {
    final source = FakeAttendanceSource(delay: Duration.zero);
    await pumpAttendance(tester, source: source);
    await markAllPresent(tester);
    source.mealCounts = const [
      ClassMealCount(
        session: MealSession.lunch,
        servings: 24,
        status: MealCountStatus.open,
      ),
    ];
    await saveSheet(tester);
    await scrollToTop(tester);
    expect(find.text('Trưa: 24 suất'), findsOneWidget);
    expect(find.text('Đang nhận báo ăn'), findsOneWidget);
  });

  testWidgets('không tải được số suất ⇒ ẩn thẻ, vẫn điểm danh được', (
    tester,
  ) async {
    final source = FakeAttendanceSource(delay: Duration.zero)
      ..failMealCounts = true;
    await pumpAttendance(tester, source: source);
    expect(find.text('Suất ăn của lớp'), findsNothing);
    await markAllPresent(tester);
    expect(countOf('Chưa ĐD'), '0');
  });

  testWidgets('Lớp rỗng', (tester) async {
    await pumpAttendance(tester, mode: FakeMode.empty);
    expect(find.text('Lớp chưa có trẻ'), findsOneWidget);
  });

  testWidgets('Lỗi tải ⇒ thử lại', (tester) async {
    await pumpAttendance(tester, mode: FakeMode.error);
    expect(find.text('Chưa tải được danh sách lớp'), findsOneWidget);
  });

  testWidgets('AC-10: chữ lớn 2.0 ở 360×800 không tràn layout', (tester) async {
    await pumpAttendance(tester, textScale: 2);
    expect(tester.takeException(), isNull);
  });
}
