import 'dart:typed_data';

import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/features/kitchen/kitchen_menu/domain/kitchen_menu.dart';
import 'package:carenest_app/features/kitchen/meal_photos/domain/kitchen_meal_photos.dart';
import 'package:carenest_app/features/kitchen/shared/kitchen_day_api.dart';

/// Thực đơn ngày cho bếp từ BE `GET /nutrition/kitchen/day?date` (phương án B, user 25/11): món theo
/// bữa × khối của tuần đã công bố; BE không trả món khi tuần còn nháp.
class LiveKitchenMenuSource implements KitchenMenuSource {
  LiveKitchenMenuSource(this._api);

  final MobileApi _api;

  @override
  Future<KitchenMenuDay> loadDay([DateTime? date]) async {
    final path = date == null
        ? '/nutrition/kitchen/day'
        : '/nutrition/kitchen/day?date=${apiDate(date)}';
    final day = await _api.json('GET', path) as Map? ?? const {};
    final bySession = <String, List<MenuBlockDishes>>{};
    for (final menu in KitchenDayData.maps(day['menu'])) {
      (bySession['${menu['session']}'] ??= []).add(
        MenuBlockDishes(
          label: kitchenBlockLabels['${menu['menuBlock']}'] ?? '',
          dishes: [
            for (final dish in KitchenDayData.maps(menu['dishes']))
              KitchenDish(
                name: '${dish['name'] ?? ''}',
                allergens: [
                  for (final a in KitchenDayData.maps(dish['allergens']))
                    '${a['name'] ?? ''}',
                ],
                warnings: [
                  for (final w in KitchenDayData.maps(dish['allergyWarnings']))
                    DishAllergyWarning(
                      allergen: '${(w['allergen'] as Map?)?['name'] ?? ''}',
                      byClass: _byClass(w['byClass']),
                    ),
                ],
              ),
          ],
        ),
      );
    }
    // Nhà trẻ trước Mẫu giáo như Web
    for (final blocks in bySession.values) {
      blocks.sort(
        (a, b) => (a.label == 'Nhà trẻ' ? 0 : 1).compareTo(
          b.label == 'Nhà trẻ' ? 0 : 1,
        ),
      );
    }
    final menuDate = DateTime.parse('${day['date']}');
    final published = day['menuStatus'] == 'PUBLISHED';
    final dayOff = day['dayOff'] == true;
    final photos = <String, List<SamplePhoto>>{};
    var photoLoadFailed = false;
    if (published && !dayOff && bySession.isNotEmpty) {
      try {
        final response = await _api.json(
          'GET',
          '/nutrition/meal-photos?date=${apiDate(menuDate)}',
        );
        for (final photo in KitchenDayData.maps(response)) {
          (photos['${photo['session']}'] ??= []).add(
            SamplePhoto(
              id: '${photo['id']}',
              postedAt: DateLabels.time24(
                DateTime.parse('${photo['uploadedAt']}').toLocal(),
              ),
            ),
          );
        }
      } catch (_) {
        photoLoadFailed = true;
      }
    }
    return KitchenMenuDay(
      date: menuDate,
      published: published,
      isDayOff: dayOff,
      photoLoadFailed: photoLoadFailed,
      unmatched: [
        for (final u in KitchenDayData.maps(day['unmatchedAllergies']))
          '${u['name'] ?? ''} — ${_byClass(u['byClass']).join(', ')}',
      ],
      sessions: [
        for (final session in kitchenSessionOrder)
          if (bySession[session] case final blocks?)
            MenuSessionDishes(
              session: session,
              label: kitchenSessionLabels[session] ?? '',
              blocks: blocks,
              photos: photos[session] ?? const [],
            ),
      ],
    );
  }

  @override
  Future<Uint8List> loadPhoto(String photoId) =>
      _api.binary('/nutrition/meal-photos/$photoId/content');

  /// "Mầm 1: 2 trẻ" — chỉ số trẻ, không tên (AUTH-05).
  static List<String> _byClass(Object? list) => [
    for (final c in KitchenDayData.maps(list))
      '${c['classroomName'] ?? ''}: ${KitchenDayData.count(c['count'])} trẻ',
  ];
}
