import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:carenest_app/features/kitchen/meal_photos/domain/kitchen_meal_photos.dart';
import 'package:carenest_app/features/kitchen/shared/kitchen_day_api.dart';

/// Ảnh mẫu từ BE (NUT-16): ảnh theo điểm trường × ngày × bữa (`GET /nutrition/meal-photos?date`),
/// chụp thêm theo bữa (`POST` multipart `file` + `session`), giờ đăng `GET /nutrition/meal-photo-windows`.
/// Bữa cần chụp = bữa có trong thực đơn đã công bố hoặc sổ báo ăn hôm nay.
class LiveKitchenPhotoSource extends ChangeNotifier
    implements KitchenPhotoSource {
  LiveKitchenPhotoSource(this._api, {this.clock});

  final MobileApi _api;
  // Cùng ảnh chụp giữ nguyên mã khi bấm Đăng lại sau lỗi mạng.
  final _captures = Expando<String>();
  static final _random = Random.secure();

  static String _newCaptureId() {
    final value = List.generate(16, (_) => _random.nextInt(256));
    value[6] = (value[6] & 15) | 64;
    value[8] = (value[8] & 63) | 128;
    final hex = value.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return [
      hex.substring(0, 8),
      hex.substring(8, 12),
      hex.substring(12, 16),
      hex.substring(16, 20),
      hex.substring(20),
    ].join('-');
  }

  final DateTime Function()? clock;
  MobileDevClock? get devClock =>
      MobileDevClock.supports(Uri.parse(_api.baseUrl)) ? _api.devClock : null;

  DateTime _now() {
    final time = clock?.call();
    if (time != null) {
      return DateTime.utc(
        time.year,
        time.month,
        time.day,
        time.hour,
        time.minute,
        time.second,
        time.millisecond,
        time.microsecond,
      );
    }
    return devClock?.vietnamTime ??
        DateTime.now().toUtc().add(const Duration(hours: 7));
  }

  @override
  Future<KitchenPhotoDay> loadToday() async {
    final data = await KitchenDayData.load(_api);
    final date = data.date;
    final results = await Future.wait([
      _api.json('GET', '/nutrition/meal-photo-windows'),
      _api.json('GET', '/nutrition/meal-photos?date=${apiDate(date)}'),
    ]);
    final windows = {
      for (final window in KitchenDayData.maps(results[0]))
        '${window['session']}': window,
    };
    final photos = <String, List<Map<Object?, Object?>>>{};
    for (final photo in KitchenDayData.maps(results[1])) {
      (photos[photo['session'].toString()] ??= []).add(photo);
    }
    final eaten = {
      for (final menu in KitchenDayData.maps(data.day['menu']))
        '${menu['session']}',
      for (final count in KitchenDayData.maps(data.counts['counts']))
        '${count['session']}',
    };
    // Thực đơn chưa công bố và chưa có sổ báo ăn: hiện mọi bữa có giờ đăng
    final sessions = {
      ...(eaten.isEmpty ? windows.keys : eaten),
      ...photos.keys,
    };
    final now = _now();
    var next = DateTime.utc(now.year, now.month, now.day + 1);
    for (final window in windows.values) {
      final start = _at(date, window['startTime']);
      final end = _at(
        date,
        window['endTime'],
      )?.add(const Duration(milliseconds: 1));
      for (final boundary in [start, end].whereType<DateTime>()) {
        if (boundary.isAfter(now) && boundary.isBefore(next)) {
          next = boundary;
        }
      }
    }
    return KitchenPhotoDay(
      refreshAfter: next.difference(now),
      date: date,
      // BE chưa trả tên điểm trường cho bếp ⇒ ẩn
      campusLabel: '',
      isDayOff: data.dayOff,
      meals: [
        for (final session in kitchenSessionOrder)
          if (sessions.contains(session))
            _meal(
              session,
              windows[session],
              photos[session] ?? const [],
              date,
              now,
            ),
      ],
    );
  }

  @override
  Future<KitchenPhotoDay> addPhoto({
    required String mealId,
    required Uint8List bytes,
  }) async {
    final captureId = _captures[bytes] ??= _newCaptureId();
    await _api.multipart(
      'POST',
      '/nutrition/meal-photos?session=$mealId&captureId=$captureId',
      field: 'file',
      bytes: bytes,
      filename: 'meal-$mealId.jpg',
      contentType: 'image/jpeg',
    );
    notifyListeners();
    try {
      return await loadToday();
    } catch (error) {
      throw PhotoRefreshFailure(error);
    }
  }

  @override
  Future<Uint8List> loadPhoto(String photoId) =>
      _api.binary('/nutrition/meal-photos/$photoId/content');

  @override
  Future<void> deletePhoto(String photoId) async {
    try {
      await _api.json('DELETE', '/nutrition/meal-photos/$photoId');
    } on ApiFailure catch (e) {
      // Ảnh có thể đã được xóa trước khi thiết bị nhận phản hồi.
      if (e.status != 404 || e.errorCode != 6068) rethrow;
    }
    notifyListeners();
  }

  SampleMeal _meal(
    String session,
    Map<Object?, Object?>? window,
    List<Map<Object?, Object?>> photos,
    DateTime date,
    DateTime now,
  ) {
    final opens = _time(window?['startTime']);
    final closes = _time(window?['endTime']);
    final start = _at(date, window?['startTime']);
    final end = _at(date, window?['endTime']);
    final state = start == null || end == null
        ? PhotoWindow.notSet
        : now.isBefore(start)
        ? PhotoWindow.upcoming
        : now.isAfter(end)
        ? PhotoWindow.closed
        : PhotoWindow.open;
    return SampleMeal(
      id: session,
      name: kitchenSessionLabels[session] ?? '',
      window: state,
      opensAt: opens,
      closesAt: closes,
      minutesLeft: state == PhotoWindow.open
          ? end!.difference(now).inMinutes
          : null,
      photos: [
        for (final photo in photos)
          SamplePhoto(
            id: '${photo['id']}',
            postedAt: _hhmm(DateTime.parse('${photo['uploadedAt']}').toLocal()),
          ),
      ],
    );
  }

  /// "07:30:00" ⇒ "07:30"
  static String? _time(Object? value) => switch (value) {
    final String text when text.length >= 5 => text.substring(0, 5),
    _ => null,
  };

  static DateTime? _at(DateTime date, Object? time) =>
      time is String ? DateTime.tryParse('${apiDate(date)}T${time}Z') : null;

  static String _hhmm(DateTime time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';
}
