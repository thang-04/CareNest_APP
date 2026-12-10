import 'package:carenest_app/features/parent/leave_notice/domain/leave_notice.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';

/// Nguồn dữ liệu đơn xin nghỉ; bản thật gọi BE `POST /leave-requests`, `GET /leave-requests/me`.
abstract interface class LeaveNoticeSource {
  DateTime get today;
  Future<List<LeaveNotice>> loadNotices(String childId);
  Future<LeaveNotice> submit(LeaveNoticeDraft draft);
  Future<LeaveAttendanceSchedule> loadAttendanceSchedule(DateTime date);

  /// Huỷ đơn (BE `PATCH /leave-requests/{id}/cancel`): BE huỷ phần ngày còn huỷ được, ngày đã qua
  /// giờ chốt giữ "Vắng có phép" (user chốt 14/11); trả đơn sau khi huỷ.
  Future<LeaveNotice> cancel(String noticeId);

  /// Xem trước ngày áp dụng, ngày bỏ qua và bữa ăn trong khoảng chọn.
  Future<LeaveMealPlan> loadMealPlan(
    String childId,
    DateTime from,
    DateTime to,
    LeaveSession session,
  );
}

/// Dữ liệu giả theo mockup P04, không phải dữ liệu thật của trẻ.
class FakeLeaveNoticeSource implements LeaveNoticeSource {
  FakeLeaveNoticeSource({
    this.mode = FakeMode.data,
    this.delay = const Duration(milliseconds: 400),
  });

  /// Một bản dùng chung giữa form và danh sách trong app, để đơn vừa gửi hiện ở danh sách.
  static final shared = FakeLeaveNoticeSource();

  final FakeMode mode;
  final Duration delay;

  late final List<LeaveNotice> _notices = mode == FakeMode.empty
      ? []
      : [
          LeaveNotice(
            id: 'leave-3',
            childId: 'child-1',
            from: DateTime(2026, 10, 13),
            to: DateTime(2026, 10, 13),
            schoolDays: [DateTime(2026, 10, 13)],
            session: LeaveSession.fullDay,
            reason: 'Khám răng định kỳ',
            status: LeaveNoticeStatus.submitted,
          ),
          LeaveNotice(
            id: 'leave-2',
            childId: 'child-1',
            from: DateTime(2026, 9, 28),
            to: DateTime(2026, 9, 28),
            schoolDays: [DateTime(2026, 9, 28)],
            session: LeaveSession.afternoon,
            reason: 'Bé sốt nhẹ',
            status: LeaveNoticeStatus.submitted,
            seenByTeacher: true,
            eats: true,
            eatsMeals: [LeaveMeal.morningSnack, LeaveMeal.lunch],
          ),
          LeaveNotice(
            id: 'leave-1',
            childId: 'child-1',
            from: DateTime(2026, 9, 15),
            to: DateTime(2026, 9, 15),
            schoolDays: [DateTime(2026, 9, 15)],
            session: LeaveSession.fullDay,
            reason: 'Việc gia đình',
            status: LeaveNoticeStatus.submitted,
            seenByTeacher: true,
          ),
        ];

  @override
  DateTime get today => FakeParentHomeSource.today;

  @override
  Future<LeaveAttendanceSchedule> loadAttendanceSchedule(DateTime date) async {
    await Future<void>.delayed(delay);
    if (mode == FakeMode.error) {
      throw StateError('Không tải được giờ sinh hoạt');
    }
    return const LeaveAttendanceSchedule(
      attendanceCutoff: '08:30',
      afternoonStart: '13:30',
    );
  }

  @override
  Future<List<LeaveNotice>> loadNotices(String childId) async {
    await Future<void>.delayed(delay);
    if (mode == FakeMode.error) {
      throw StateError('Không tải được dữ liệu giả');
    }
    return _notices.where((notice) => notice.childId == childId).toList();
  }

  @override
  Future<LeaveMealPlan> loadMealPlan(
    String childId,
    DateTime from,
    DateTime to,
    LeaveSession session,
  ) async {
    await Future<void>.delayed(delay);
    if (mode == FakeMode.error) {
      throw StateError('Không tải được dữ liệu giả');
    }
    final plan = _mealPlan(session);
    return LeaveMealPlan(
      offMeals: plan.offMeals,
      keptMeals: plan.keptMeals,
      appliedDates: _datesInRange(from, to),
    );
  }

  List<DateTime> _datesInRange(DateTime from, DateTime to) => [
    for (
      var day = from;
      !day.isAfter(to);
      day = DateTime(day.year, day.month, day.day + 1)
    )
      day,
  ];

  /// Giả lập cách BE chia (ATT-12): buổi sáng = Phụ sáng + Trưa, buổi chiều = Xế; nhóm tuổi giả có đủ 3 bữa.
  LeaveMealPlan _mealPlan(LeaveSession session) {
    const morning = [LeaveMeal.morningSnack, LeaveMeal.lunch];
    const afternoon = [LeaveMeal.afternoonSnack];
    return switch (session) {
      LeaveSession.fullDay => const LeaveMealPlan(
        offMeals: [...morning, ...afternoon],
        keptMeals: [],
      ),
      LeaveSession.morning => const LeaveMealPlan(
        offMeals: morning,
        keptMeals: afternoon,
      ),
      LeaveSession.afternoon => const LeaveMealPlan(
        offMeals: afternoon,
        keptMeals: morning,
      ),
    };
  }

  @override
  Future<LeaveNotice> cancel(String noticeId) async {
    await Future<void>.delayed(delay);
    final index = _notices.indexWhere((notice) => notice.id == noticeId);
    final old = _notices[index];
    final cancelled = LeaveNotice(
      id: old.id,
      childId: old.childId,
      from: old.from,
      to: old.to,
      session: old.session,
      reason: old.reason,
      status: LeaveNoticeStatus.cancelled,
      seenByTeacher: old.seenByTeacher,
      eats: old.eats,
      eatsMeals: old.eatsMeals,
      noticeOnly: old.noticeOnly,
      skippedDates: old.skippedDates,
      schoolDays: old.schoolDays,
    );
    _notices[index] = cancelled;
    return cancelled;
  }

  @override
  Future<LeaveNotice> submit(LeaveNoticeDraft draft) async {
    await Future<void>.delayed(delay);
    final kept = _mealPlan(draft.session).keptMeals;
    final notice = LeaveNotice(
      id: 'leave-${_notices.length + 1}',
      childId: draft.childId,
      from: draft.from,
      to: draft.to,
      session: draft.session,
      reason: draft.reason,
      status: LeaveNoticeStatus.submitted,
      eats: kept.isEmpty ? null : (draft.eats ?? true),
      eatsMeals: kept,
      schoolDays: _datesInRange(draft.from, draft.to),
    );
    _notices.insert(0, notice);
    return notice;
  }
}
