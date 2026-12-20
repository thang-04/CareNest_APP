import 'package:carenest_app/features/parent/school_year/domain/child_school_year.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/features/parent/my_child/domain/my_child.dart';
import 'package:carenest_app/features/parent/my_child/domain/school_hours.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';
import 'package:carenest_app/features/teacher/daily_health/domain/daily_health.dart';
import 'package:carenest_app/features/teacher/pickup/domain/pickup.dart';

/// "Bé của tôi" từ BE: hồ sơ = `GET /children/{id}/profile`; điểm danh tháng =
/// `GET /children/{id}/attendance` + sức khỏe đầu ngày `GET /children/{id}/daily-health/parent` (ATT-15).
class LiveMyChildSource implements MyChildSource {
  LiveMyChildSource(this._api, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final MobileApi _api;
  final DateTime Function() _clock;

  /// EDU-37: `GET /children/{id}/activities?date=` — dòng hoạt động của giáo án ngày đã ban hành.
  @override
  Future<ActivityDay> loadActivities(String childId, {DateTime? date}) async {
    final query = date == null ? '' : '?date=${apiDate(date)}';
    final data =
        await _api.json('GET', '/children/$childId/activities$query') as Map? ??
        const {};
    return ActivityDay(
      date: switch (data['date']) {
        final String day => DateTime.parse(day),
        _ => date ?? DateTime.now(),
      },
      groups: [
        for (final row
            in (data['activities'] as List? ?? const []).whereType<Map>())
          ActivityGroup(
            label: '${row['label'] ?? ''}',
            items: [
              for (final item in row['items'] as List? ?? const []) '$item',
            ],
          ),
      ],
    );
  }

  /// ATT-06: `GET /parent/attendance-schedule` — không gửi ngày ⇒ BE lấy hôm nay theo giờ trường.
  @override
  Future<SchoolHours> loadSchoolHours() async {
    final data = await _api.json('GET', '/parent/attendance-schedule') as Map;
    final upcoming = data['upcoming'] as Map?;
    return SchoolHours(
      times: _schoolTimes(data),
      effectiveFrom: switch (data['effectiveFrom']) {
        final String day => DateTime.parse(day),
        _ => null,
      },
      upcoming: upcoming == null
          ? null
          : SchoolHoursChange(
              effectiveFrom: DateTime.parse(
                upcoming['effectiveFrom']! as String,
              ),
              times: _schoolTimes(upcoming),
            ),
    );
  }

  static SchoolTimes _schoolTimes(Map<Object?, Object?> data) => SchoolTimes(
    dropoffOpenFrom: apiLocalTime(data['dropoffOpenFrom']),
    morningStart: apiLocalTime(data['morningStart']),
    morningCutoff: apiLocalTime(data['attendanceCutoff']),
    morningEnd: apiLocalTime(data['morningEnd']),
    afternoonStart: apiLocalTime(data['afternoonStart']),
    latestAfternoonArrival: apiLocalTime(data['latestAfternoonArrival']),
    fullDayPickupFrom: apiLocalTime(data['fullDayPickupFrom']),
    pickupStart: apiLocalTime(data['pickupStart']),
    pickupEnd: apiLocalTime(data['pickupEnd']),
    afternoonEnd: apiLocalTime(data['afternoonEnd']),
  );

  /// PAR-04: `GET /children/{id}/teachers` — GV đang dạy lớp, chủ nhiệm trước (BE xếp).
  @override
  Future<List<ChildTeacher>> loadTeachers(String childId) async {
    final data = await _api.json('GET', '/children/$childId/teachers');
    return [
      for (final item in (data as List? ?? const []).whereType<Map>())
        ChildTeacher(
          fullName: '${item['fullName'] ?? ''}',
          homeroom: item['homeroom'] == true,
          phone: switch (item['phone']) {
            final String phone when phone.isNotEmpty => phone,
            _ => null,
          },
        ),
    ];
  }

  @override
  Future<AttendanceMonth> loadAttendance(
    String childId, {
    ChildSchoolYear? year,
    DateTime? month,
  }) async {
    final now = _clock();
    final today = DateTime(now.year, now.month, now.day);
    if (year != null) {
      // Năm đang chọn: tháng phụ huynh xem, mặc định tháng hôm nay hoặc tháng cuối năm; năm chưa bắt đầu ⇒ trống
      final range = year.monthRange(today, month: month);
      if (range == null) {
        return AttendanceMonth(
          month: month ?? DateTime(today.year, today.month),
          presentCount: 0,
          excusedCount: 0,
          absentCount: 0,
          days: const [],
        );
      }
      final query = 'from=${apiDate(range.from)}&to=${apiDate(range.to)}';
      final results = await Future.wait([
        _api.json('GET', '/children/$childId/attendance?$query'),
        _api.json('GET', '/children/$childId/daily-health/parent?$query'),
      ]);
      return _month(DateTime(range.to.year, range.to.month), results);
    }
    final thisMonth = DateTime(now.year, now.month);
    final monday = mondayOf(today);
    // Tới hôm nay, không tới cuối tháng: BE từ chối khoảng vượt cuối năm học (4109).
    // Tháng khai giảng: ngày 1 có thể trước năm học ⇒ thu hẹp về tuần này, rồi hôm nay.
    final results = await loadFromNearestStart(
      [
        thisMonth,
        if (monday.isAfter(thisMonth)) monday,
        if (today.isAfter(monday) && today.isAfter(thisMonth)) today,
      ],
      (from) {
        final query = 'from=${apiDate(from)}&to=${apiDate(today)}';
        return Future.wait([
          _api.json('GET', '/children/$childId/attendance?$query'),
          _api.json('GET', '/children/$childId/daily-health/parent?$query'),
        ]);
      },
      // Ngoài năm học (hè): tháng không có ngày học
      outsideYear: () => const [<String, Object?>{}, <Object>[]],
    );
    return _month(thisMonth, results);
  }

  AttendanceMonth _month(DateTime month, List<Object?> results) {
    final data = results[0] as Map? ?? const {};
    final totals = data['totals'] as Map? ?? const {};
    // BE xếp mới nhất trước ⇒ giữ lần ghi đầu tiên của mỗi ngày
    final health = <String, Map>{};
    for (final entry in (results[1] as List? ?? const []).whereType<Map>()) {
      health.putIfAbsent('${entry['date']}', () => entry);
    }
    return AttendanceMonth(
      month: month,
      presentCount: _count(totals['present']),
      excusedCount: _count(totals['excused']),
      absentCount: _count(totals['absent']),
      days: [
        for (final day in (data['days'] as List? ?? const []).whereType<Map>())
          if (_dayStatus(day['status'], health['${day['date']}'])
              case final status?)
            _day(day, status, health['${day['date']}']),
      ],
    );
  }

  @override
  Future<ChildProfile> loadProfile(String childId) async {
    final data = await _api.json('GET', '/children/$childId/profile') as Map;
    final child = data['child'] as Map? ?? const {};
    final cls = data['cls'] as Map?;
    final declaration = data['declaration'] as Map?;
    final history = declaration?['medicalHistory'] as Map?;
    final allergies = declaration?['allergies'] as Map?;
    return ChildProfile(
      id: childId,
      fullName: child['fullName']?.toString() ?? '',
      className: (child['className'] ?? cls?['name'])?.toString() ?? '',
      birthDate: switch (child['dateOfBirth']) {
        final String date => DateLabels.date(DateTime.parse(date)),
        _ => '',
      },
      gender: switch (child['gender']) {
        'MALE' => 'Nam',
        'FEMALE' => 'Nữ',
        _ => '',
      },
      health: DeclaredHealth(
        allergyState: _state(allergies?['state']),
        allergies: [
          for (final item in allergies?['items'] as List? ?? const []) '$item',
        ],
        diet: _item(declaration?['diet']),
        selfHistory: _item(history?['self']),
        familyHistory: _item(history?['family']),
      ),
      // Chỉ quan hệ, tên, SĐT; số CCCD trong hồ sơ không hiện cho phụ huynh
      guardians: [
        for (final g
            in (child['guardians'] as List? ?? const []).whereType<Map>())
          Guardian(
            id: g['id']?.toString(),
            relation:
                _label(
                  GuardianRelationship.values,
                  g['relation'],
                  (r) => r.code,
                  (r) => r.label,
                ) ??
                GuardianRelationship.other.label,
            name: g['fullName']?.toString() ?? '',
            phone: g['phone']?.toString(),
          ),
      ],
    );
  }

  static double _count(Object? value) => (value as num?)?.toDouble() ?? 0;

  /// Không phải ngày học / chưa vào lớp ⇒ bỏ; chưa điểm danh ⇒ chỉ giữ khi đã có sức khỏe đầu ngày.
  static AttendanceDayStatus? _dayStatus(Object? code, Map? health) =>
      switch (code) {
        'PRESENT' => AttendanceDayStatus.present,
        'ABSENT_EXCUSED' => AttendanceDayStatus.excused,
        'ABSENT' => AttendanceDayStatus.absent,
        'NOT_RECORDED' when health != null => AttendanceDayStatus.notRecorded,
        _ => null,
      };

  static AttendanceDay _day(
    Map<Object?, Object?> day,
    AttendanceDayStatus status,
    Map<Object?, Object?>? health,
  ) {
    final eaten = _meals(day['mealsEaten']);
    final pickupName = (day['pickedUpByName'] as String?)?.trim();
    final pickupInstant = DateTime.tryParse(day['pickedUpAt'] as String? ?? '');
    final schoolTime = pickupInstant?.toUtc().add(const Duration(hours: 7));
    return AttendanceDay(
      date: DateTime.parse(day['date']! as String),
      status: status,
      arrivedAt: switch (day['arrivedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
      mealsLine: eaten.isEmpty ? null : 'đã ăn ${eaten.join(' · ')}',
      mealCancelled: (day['cancelledMeals'] as List? ?? const []).isNotEmpty,
      pickupLine: switch ((pickupName, schoolTime)) {
        (null || '', _) => null,
        (final name, null) => name,
        (final name, final at?) => '${DateLabels.time24(at)} · $name',
      },
      absentPart: switch (day['absentPart']) {
        'MORNING' => AbsentPart.morning,
        'AFTERNOON' => AbsentPart.afternoon,
        _ => null,
      },
      // Không có nhiệt độ / biểu hiện / lời cô ⇒ không hiện dòng trống
      healthLine: switch (health == null ? '' : _healthLine(health)) {
        '' => null,
        final line => line,
      },
      healthNote: switch (health?['note']?.toString().trim()) {
        final String note when note.isNotEmpty => note,
        _ => null,
      },
    );
  }

  static List<String> _meals(Object? codes) => [
    for (final code in codes as List? ?? const [])
      ?switch (code) {
        'MORNING' => 'sáng',
        'LUNCH' => 'trưa',
        'AFTERNOON' => 'chiều',
        _ => null,
      },
  ];

  static String _healthLine(Map<Object?, Object?> health) {
    final symptoms = [
      for (final code in health['symptoms'] as List? ?? const [])
        ?_label(HealthSymptom.values, code, (s) => s.code, (s) => s.label),
    ];
    return [
      if (health['temperature'] case final num t)
        '${t.toStringAsFixed(1).replaceAll('.', ',')} °C',
      if (symptoms.isNotEmpty) symptoms.join(', '),
    ].join(' · ');
  }

  static DeclarationState _state(Object? code) => switch (code) {
    'REPORTED' => DeclarationState.reported,
    'NONE_REPORTED' => DeclarationState.noneReported,
    _ => DeclarationState.notProvided,
  };

  static DeclaredItem _item(Object? answer) {
    final map = answer as Map?;
    return switch (_state(map?['state'])) {
      DeclarationState.reported => DeclaredItem.reported(
        map?['text']?.toString() ?? '',
      ),
      DeclarationState.noneReported => const DeclaredItem.noneReported(),
      DeclarationState.notProvided => const DeclaredItem.notProvided(),
    };
  }

  /// Nhãn tiếng Việt của mã enum BE (dùng chung bảng nhãn với màn GV).
  static String? _label<T>(
    List<T> values,
    Object? code,
    String Function(T) codeOf,
    String Function(T) labelOf,
  ) {
    for (final value in values) {
      if (codeOf(value) == code) return labelOf(value);
    }
    return null;
  }
}
