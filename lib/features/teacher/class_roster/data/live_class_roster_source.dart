import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/teacher/class_roster/data/live_teacher_classes.dart';
import 'package:carenest_app/features/teacher/class_roster/domain/class_roster.dart';
import 'package:carenest_app/features/teacher/pickup/domain/pickup.dart';
import 'package:carenest_app/features/teacher/school_year/presentation/selected_school_year.dart';

/// Danh sách lớp từ BE: trẻ = `GET /children?classId=` (mọi trạng thái, như Web; lọc ở màn), tên lớp = `GET /attendance/classes`.
/// BE chưa trả tên điểm trường cho giáo viên ⇒ `campusName` rỗng (màn ẩn).
class LiveClassRosterSource implements ClassRosterSource {
  LiveClassRosterSource(
    this._api, {
    DateTime Function()? clock,
    String? Function()? schoolYearId,
  }) : _clock = clock ?? DateTime.now,
       _schoolYearId = schoolYearId ?? (() => SelectedSchoolYear.apiYearId);

  final MobileApi _api;
  final DateTime Function() _clock;
  final String? Function() _schoolYearId;

  @override
  Future<ClassRoster> loadRoster(String classId) async {
    final yearId = _schoolYearId();
    final classes = loadTeacherClasses(_api, schoolYearId: yearId);
    if (yearId != null) {
      final info = (await classes).where((c) => c.id == classId).firstOrNull;
      if (info != null && info.historicalReadOnly) {
        if (info.lastReadableDate case final day?) {
          return _loadHistoricalRoster(info, day);
        }
      }
    }
    final yearQuery = yearId == null ? '' : '&schoolYear=$yearId';
    final results = await Future.wait<Object?>([
      _api.json('GET', '/children?classId=$classId&size=100$yearQuery'),
      classes,
    ]);
    final page = results[0] as Map? ?? const {};
    final options = results[1]! as List<TeacherClass>;
    final name = options.where((c) => c.id == classId).firstOrNull?.name;
    final items = (page['items'] as List? ?? const []).whereType<Map>();
    return ClassRoster(
      classId: classId,
      className: name ?? items.firstOrNull?['className']?.toString() ?? '',
      campusName: '',
      kids: [for (final child in items) _kid(child)],
    );
  }

  // /children chỉ trả hồ sơ hiện tại. Sổ điểm danh kiểm quyền theo đúng ngày được phân công.
  Future<ClassRoster> _loadHistoricalRoster(
    TeacherClass info,
    DateTime day,
  ) async {
    final sheet =
        await _api.json(
              'GET',
              '/classes/${info.id}/attendance?date=${apiDate(day)}',
            )
            as Map? ??
        const {};
    final rows = (sheet['children'] as List? ?? const []).whereType<Map>();
    return ClassRoster(
      classId: info.id,
      className: sheet['className']?.toString() ?? info.name,
      campusName: '',
      kids: [
        for (final row in rows)
          if (row['child'] case final Map child)
            RosterKid(
              id: '${child['id']}',
              fullName: child['fullName']?.toString() ?? '',
              dateOfBirth: DateTime.tryParse('${child['dateOfBirth']}'),
              ageLabel: _age(child['dateOfBirth'], at: day),
              guardianLine: '',
              status: child['historyStatus'] == 'LEFT_SCHOOL'
                  ? RosterKidStatus.left
                  : RosterKidStatus.active,
              tag: child['hasAllergy'] == true
                  ? const RosterTag(RosterTagKind.allergy, 'Có dị ứng')
                  : null,
            ),
      ],
    );
  }

  RosterKid _kid(Map<Object?, Object?> child) {
    final allergies = [
      for (final item in child['allergies'] as List? ?? const []) '$item',
    ];
    return RosterKid(
      id: '${child['id']}',
      fullName: child['fullName']?.toString() ?? '',
      ageLabel: _age(child['dateOfBirth']),
      guardianLine: _guardian(child['guardians']),
      dateOfBirth: DateTime.tryParse('${child['dateOfBirth']}'),
      status: switch (child['status']) {
        'PENDING_PLACEMENT' => RosterKidStatus.pendingPlacement,
        'LEFT' => RosterKidStatus.left,
        _ => RosterKidStatus.active,
      },
      tag: allergies.isEmpty
          ? null
          : RosterTag(RosterTagKind.allergy, 'Dị ứng ${allergies.join(', ')}'),
    );
  }

  String _age(Object? dateOfBirth, {DateTime? at}) {
    if (dateOfBirth is! String) return '';
    final born = DateTime.tryParse(dateOfBirth);
    if (born == null) return '';
    final now = at ?? _clock();
    var years = now.year - born.year;
    if (now.month < born.month ||
        (now.month == born.month && now.day < born.day)) {
      years--;
    }
    return years < 0 ? '' : '$years tuổi';
  }

  /// "Mẹ: 0912345678" của phụ huynh đầu tiên có SĐT; BE đã bỏ CCCD, email ở danh sách.
  String _guardian(Object? guardians) {
    for (final g in (guardians as List? ?? const []).whereType<Map>()) {
      final phone = g['phone']?.toString() ?? '';
      if (phone.isEmpty) continue;
      final relation = GuardianRelationship.values
          .where((r) => r.code == g['relation'])
          .firstOrNull;
      return '${relation?.label ?? g['fullName'] ?? ''}: $phone';
    }
    return '';
  }
}
