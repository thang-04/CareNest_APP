import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/teacher/activity_schedule/domain/activity_schedule.dart';
import 'package:carenest_app/features/teacher/class_roster/data/live_teacher_classes.dart';

/// Hoạt động dạy học lấy từ kế hoạch ngày đã ban hành; ứng dụng chỉ xem.
class LiveActivityScheduleSource implements ActivityScheduleSource {
  LiveActivityScheduleSource(this._api, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final MobileApi _api;
  final DateTime Function() _clock;

  DateTime get today => _api.devClock?.businessNow() ?? _clock();

  Future<DateTime?> lastReadableDate(
    String classId,
    String schoolYearId,
  ) async {
    final classes = await loadTeacherClasses(_api, schoolYearId: schoolYearId);
    return classes.where((c) => c.id == classId).firstOrNull?.lastReadableDate;
  }

  @override
  Future<WeekSchedule> loadWeek(String classId, {DateTime? weekOf}) async {
    final now = weekOf ?? today;
    final monday = DateTime(
      now.year,
      now.month,
      now.day - (now.weekday - DateTime.monday),
    );
    final data =
        await _api.json(
              'GET',
              '/classes/$classId/teaching-activities?weekStart=${apiDate(monday)}',
            )
            as Map? ??
        const {};
    final weekStart = DateTime.tryParse('${data['weekStart']}') ?? monday;
    final days = <int, List<ScheduleEntry>>{};
    for (final raw in (data['days'] as List? ?? const []).whereType<Map>()) {
      final date = DateTime.tryParse('${raw['date']}');
      if (date == null) continue;
      final entries = <ScheduleEntry>[];
      for (final activity
          in (raw['activities'] as List? ?? const []).whereType<Map>()) {
        final title = activity['label']?.toString().trim() ?? '';
        final topic = activity['topic']?.toString().trim() ?? '';
        if (title.isEmpty && topic.isEmpty) continue;
        entries.add(
          ScheduleEntry(
            title: title.isEmpty ? topic : title,
            detail: topic.isEmpty || topic == title ? null : topic,
            goals: [
              for (final goal
                  in (activity['goals'] as List? ?? const []).whereType<Map>())
                if ((goal['text']?.toString().trim() ?? '').isNotEmpty)
                  ScheduleGoal(
                    id: '${goal['id']}',
                    number: (goal['goalNo'] as num?)?.toInt(),
                    text: goal['text'].toString().trim(),
                  ),
            ],
          ),
        );
      }
      if (entries.isNotEmpty) days[date.weekday] = entries;
    }
    return WeekSchedule(
      weekStart: weekStart,
      theme: 'Hoạt động tuần',
      days: days,
    );
  }
}
