import 'package:flutter/foundation.dart';
import 'package:carenest_app/features/kitchen/meal_photos/domain/kitchen_meal_photos.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';

/// Ảnh mẫu giả của bếp cơ sở chính lúc 10:50 ngày 12/10: bữa phụ sáng đã có ảnh (hết giờ đăng), bữa
/// trưa đang mở chưa có ảnh, bữa chiều chưa tới giờ.
class FakeKitchenPhotoSource implements KitchenPhotoSource {
  FakeKitchenPhotoSource({
    this.mode = FakeMode.data,
    this.delay = const Duration(milliseconds: 300),
  });

  /// Một nguồn cho Trang chủ bếp và màn Ảnh mẫu khi chạy bản giả: chụp ở màn ảnh thì việc ở Trang chủ đổi theo.
  static final shared = FakeKitchenPhotoSource();

  final FakeMode mode;
  final Duration delay;

  /// Giờ giả "bây giờ", gắn cho ảnh vừa đăng
  static const _now = '10:50';

  /// Ảnh vừa chụp theo bữa.
  final Map<String, List<SamplePhoto>> _added = {};
  final _removed = <String>{};
  int _nextId = 0;

  /// Bữa: tên, giờ mở, giờ đóng, trạng thái giờ đăng, số phút còn, giờ đăng ảnh có sẵn.
  static const _meals = [
    (
      'MORNING',
      'Bữa phụ sáng',
      '07:30',
      '08:30',
      PhotoWindow.closed,
      null,
      '07:52',
    ),
    ('LUNCH', 'Bữa trưa', '10:30', '11:30', PhotoWindow.open, 40, null),
    (
      'AFTERNOON',
      'Bữa chiều',
      '14:30',
      '15:30',
      PhotoWindow.upcoming,
      null,
      null,
    ),
  ];

  KitchenPhotoDay _day() => KitchenPhotoDay(
    date: FakeParentHomeSource.today,
    campusLabel: 'Cơ sở chính',
    isDayOff: mode == FakeMode.empty,
    meals: mode == FakeMode.empty
        ? const []
        : [
            for (final (id, name, opensAt, closesAt, window, left, posted)
                in _meals)
              SampleMeal(
                id: id,
                name: name,
                window: window,
                opensAt: opensAt,
                closesAt: closesAt,
                minutesLeft: left,
                photos: [
                  if (posted != null && !_removed.contains('$id-1'))
                    SamplePhoto(id: '$id-1', postedAt: posted),
                  ...?_added[id],
                ],
              ),
          ],
  );

  @override
  Future<KitchenPhotoDay> loadToday() async {
    await Future<void>.delayed(delay);
    if (mode == FakeMode.error) throw StateError('Không tải được dữ liệu giả');
    return _day();
  }

  @override
  Future<KitchenPhotoDay> addPhoto({
    required String mealId,
    required Uint8List bytes,
  }) async {
    await Future<void>.delayed(delay);
    if (_day().meals.firstWhere((meal) => meal.id == mealId).atPhotoLimit) {
      throw StateError('Mỗi bữa chỉ được đăng tối đa 5 ảnh.');
    }
    final photos = _added[mealId] ??= [];
    photos.add(
      SamplePhoto(id: '$mealId-new-${_nextId++}', postedAt: _now, bytes: bytes),
    );
    return _day();
  }

  @override
  Future<Uint8List> loadPhoto(String photoId) =>
      Future.error(StateError('Ảnh giả không có tệp'));

  @override
  Future<void> deletePhoto(String photoId) async {
    await Future<void>.delayed(delay);
    _removed.add(photoId);
    for (final photos in _added.values) {
      photos.removeWhere((photo) => photo.id == photoId);
    }
  }
}
