import 'package:flutter/foundation.dart';

/// Trạng thái bản lưu mẫu theo BE `FoodSampleStatus` (NUT-21): bếp ghi, PHT duyệt.
enum SampleStatus { recorded, approved }

/// Trạng thái hủy mẫu theo BE `FoodSampleDisposalStatus`: chưa ghi hủy, bếp đã ghi, PHT đã duyệt.
enum SampleDisposalStatus { none, recorded, approved }

/// Một món lưu mẫu kèm ghi chú Mẫu 5 (khối lượng, dụng cụ chứa, nhiệt độ); chuỗi rỗng khi chưa ghi.
@immutable
class SampleDish {
  const SampleDish({
    required this.id,
    required this.name,
    this.blockLabel,
    this.weight = '',
    this.container = '',
    this.temperature = '',
  });

  final int id;

  /// "Cá basa sốt cà chua"
  final String name;

  /// "Nhà trẻ" khi món chỉ một khối ăn (BE `MenuBlock`, NUT-13)
  final String? blockLabel;
  final String weight;
  final String container;
  final String temperature;

  bool get hasNote =>
      weight.isNotEmpty || container.isNotEmpty || temperature.isNotEmpty;
}

/// Bản lưu mẫu một bữa (BE `FoodSampleResponse`).
@immutable
class FoodSample {
  const FoodSample({
    required this.id,
    required this.date,
    required this.session,
    required this.sessionLabel,
    required this.sampledAt,
    required this.dishes,
    required this.status,
    required this.disposableFrom,
    this.disposalStatus = SampleDisposalStatus.none,
    this.disposedAt,
    this.note = '',
    bool disposableNow = false,
    DateTime Function()? clock,
    bool? editable,
  }) : _editable = editable, // ignore: prefer_initializing_formals
       _clock = clock, // ignore: prefer_initializing_formals
       _fakeDisposableNow = disposableNow;

  final int id;
  final DateTime date;

  /// Buổi theo BE MealSession: MORNING, LUNCH, AFTERNOON
  final String session;

  /// "Bữa trưa"
  final String sessionLabel;
  final DateTime sampledAt;
  final List<SampleDish> dishes;
  final SampleStatus status;

  /// Lúc lấy mẫu + 24 giờ, BE trả
  final DateTime disposableFrom;
  final SampleDisposalStatus disposalStatus;
  final DateTime? disposedAt;
  final String note;

  final DateTime Function()? _clock;
  final bool _fakeDisposableNow;

  /// Chỉ điều khiển hiển thị. BE kiểm tra lại mốc khi ghi hủy.
  Duration? get timeUntilDisposable {
    final clock = _clock;
    return clock == null ? null : disposableFrom.difference(clock());
  }

  bool get disposableNow {
    final remaining = timeUntilDisposable;
    return remaining == null ? _fakeDisposableNow : remaining <= Duration.zero;
  }

  final bool? _editable;

  /// Cờ `editable` của BE (mẫu hôm nay, chưa duyệt, chưa ghi hủy, biên bản M5 chưa ký). Bản giả không
  /// gửi cờ ⇒ suy như BE `FoodSample.isEditable`.
  bool get editable =>
      _editable ??
      (status == SampleStatus.recorded &&
          disposalStatus == SampleDisposalStatus.none);
}

/// Một bữa hôm nay trong sổ lưu mẫu: món theo thực đơn đã công bố và bản đã ghi (nếu có).
@immutable
class SampleSession {
  const SampleSession({
    required this.session,
    required this.label,
    required this.dishes,
    this.sample,
    this.otherSamples = const [],
    this.upcoming = false,
    this.mealCountConfirmed = false,
  });

  final String session;
  final String label;

  /// Món của bữa theo thực đơn đã công bố; rỗng khi thực đơn chưa công bố
  final List<SampleDish> dishes;
  final FoodSample? sample;
  final List<FoodSample> otherSamples;

  Iterable<FoodSample> get samples sync* {
    if (sample case final first?) yield first;
    yield* otherSamples;
  }

  /// Bữa chưa tới theo giờ máy chủ: chưa có món đã nấu để lưu mẫu
  final bool upcoming;
  final bool mealCountConfirmed;
}

@immutable
class FoodSampleDay {
  const FoodSampleDay({
    required this.date,
    required this.campusLabel,
    required this.sessions,
    required this.toDispose,
    this.isDayOff = false,
    this.menuPublished = true,
    this.recentSamples = const [],
  });

  final DateTime date;

  /// "Cơ sở chính"
  final String campusLabel;
  final List<SampleSession> sessions;

  /// Mẫu các ngày trước chưa xong hủy (chưa ghi hủy hoặc chờ PHT duyệt hủy)
  final List<FoodSample> toDispose;
  final bool isDayOff;
  final bool menuPublished;
  final List<FoodSample> recentSamples;
}

/// Ghi chú Mẫu 5 của một món khi lưu (BE `FoodSampleRequest.DishDetailInput`).
@immutable
class DishNoteInput {
  const DishNoteInput({
    required this.dishId,
    required this.weight,
    required this.container,
    required this.temperature,
  });

  final int dishId;
  final String weight;
  final String container;
  final String temperature;
}

abstract interface class FoodSampleSource {
  Future<FoodSampleDay> loadToday();
  Future<List<FoodSample>> samplesOn(DateTime date);

  /// Ghi mới ([sampleId] null, giờ lấy mẫu = lúc ghi) hoặc sửa bản đã ghi; trả ngày đã cập nhật.
  Future<FoodSampleDay> saveSample({
    required String session,
    int? sampleId,
    required List<DishNoteInput> dishes,
  });

  /// Ghi hủy mẫu lúc bấm (BE `/food-samples/{id}/dispose`); trả ngày đã cập nhật.
  Future<FoodSampleDay> recordDisposal(int sampleId);
}
