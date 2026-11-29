import 'dart:typed_data';

import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/parent/parent_menu/data/live_weekly_menu_source.dart';
import 'package:carenest_app/features/parent/parent_menu/domain/weekly_menu.dart';

/// Thực đơn tuần của lớp giáo viên phụ trách (NUT-36): `GET /classes/{id}/menu?weekStart=`; ảnh bữa
/// qua `GET /classes/{id}/meal-photos/{photoId}/content` (có token, không lưu ra máy).
class LiveTeacherMenuSource implements WeeklyMenuSource {
  LiveTeacherMenuSource(this._api);

  final MobileApi _api;

  @override
  Future<WeeklyMenu> loadWeek(String classId, {DateTime? weekStart}) async {
    final query = weekStart == null ? '' : '?weekStart=${apiDate(weekStart)}';
    final data = await _api.json('GET', '/classes/$classId/menu$query') as Map;
    return WeeklyMenu(
      weekStart: DateTime.parse('${data['weekStart']}'),
      published: data['published'] == true,
      days: LiveWeeklyMenuSource.parseDays(
        data['days'],
        enrolledKey: 'inSchoolYear',
      ),
    );
  }

  @override
  Future<Uint8List?> loadPhoto(String classId, String photoId) =>
      _api.binary('/classes/$classId/meal-photos/$photoId/content');
}
