import 'package:flutter/material.dart' show DateUtils;

import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:carenest_app/features/kitchen/food_samples/domain/food_samples.dart';
import 'package:carenest_app/features/kitchen/shared/kitchen_day_api.dart';

/// Sổ lưu mẫu từ BE (NUT-21): món của bữa = thực đơn đã công bố `/nutrition/kitchen/day.menu`; bản đã
/// ghi = `GET /nutrition/food-samples` 30 ngày gần nhất (BE ≤ 93 ngày). Ghi `POST`, sửa `PUT`, hủy
/// `POST /{id}/dispose`; BE kiểm hôm nay, khóa, mốc hủy và trả lỗi ⇒ App hiện câu BE.
class LiveFoodSampleSource implements FoodSampleSource {
  LiveFoodSampleSource(this._api, {DateTime Function()? clock})
    : _clockOverride = clock;

  final MobileApi _api;
  final DateTime Function()? _clockOverride;

  MobileDevClock? get devClock =>
      MobileDevClock.supports(Uri.parse(_api.baseUrl)) ? _api.devClock : null;

  DateTime _now() {
    if (_clockOverride case final clock?) return clock();
    final simulated = devClock?.requestTime;
    return simulated == null ? DateTime.now() : DateTime.parse(simulated);
  }

  KitchenDayData? _kitchenDay;
  List<FoodSample> _samples = [];

  @override
  Future<List<FoodSample>> samplesOn(DateTime date) async {
    final day = apiDate(date);
    final result = await _api.json(
      'GET',
      '/nutrition/food-samples?from=$day&to=$day',
    );
    return KitchenDayData.maps(result).map(_sample).toList();
  }

  @override
  Future<FoodSampleDay> loadToday() async {
    final data = await KitchenDayData.load(_api);
    final date = data.date;
    final from = DateTime(date.year, date.month, date.day - 30);
    final samples = [
      for (final item in KitchenDayData.maps(
        await _api.json(
          'GET',
          '/nutrition/food-samples?from=${apiDate(from)}&to=${apiDate(date)}',
        ),
      ))
        _sample(item),
    ];
    _kitchenDay = data;
    _samples = samples;
    return _buildDay(data);
  }

  FoodSampleDay _buildDay(KitchenDayData data) {
    final date = data.date;
    final menu = _menuOf(data);
    final today = <String, List<FoodSample>>{};
    for (final sample in _samples) {
      if (DateUtils.isSameDay(sample.date, date)) {
        (today[sample.session] ??= []).add(sample);
      }
    }
    return FoodSampleDay(
      date: date,
      // BE chưa trả tên điểm trường cho bếp ⇒ ẩn
      campusLabel: '',
      isDayOff: data.dayOff,
      menuPublished: data.day['menuStatus'] == 'PUBLISHED' || menu.isNotEmpty,
      recentSamples: List.unmodifiable(_samples),
      sessions: [
        for (final session in kitchenSessionOrder)
          if (menu.containsKey(session) || today.containsKey(session))
            SampleSession(
              session: session,
              label: kitchenSessionLabels[session] ?? '',
              dishes: menu[session] ?? const [],
              mealCountConfirmed: data.confirmedCounts.any(
                (count) => count['session'] == session,
              ),
              sample: today[session]?.first,
              otherSamples: today[session]?.skip(1).toList() ?? const [],
            ),
      ],
      // Mẫu ngày trước chưa xong hủy: chưa ghi hủy hoặc chờ PHT duyệt hủy
      toDispose: [
        for (final sample in _samples)
          if (sample.date.isBefore(date) &&
              sample.disposalStatus != SampleDisposalStatus.approved)
            sample,
      ],
    );
  }

  @override
  Future<FoodSampleDay> saveSample({
    required String session,
    int? sampleId,
    required List<DishNoteInput> dishes,
  }) async {
    if (_kitchenDay == null) await loadToday();
    final data = _kitchenDay!;
    final previous = sampleId == null
        ? null
        : _samples.firstWhere((sample) => sample.id == sampleId);
    final body = {
      'date': apiDate(previous?.date ?? data.date),
      'session': session,
      'dishIds': [for (final dish in dishes) dish.dishId],
      if (previous != null) 'note': previous.note,
      'dishDetails': [
        for (final note in dishes)
          {
            'dishId': note.dishId,
            'weight': note.weight,
            'container': note.container,
            'temperature': note.temperature,
          },
      ],
    };
    final saved = await _api.json(
      sampleId == null ? 'POST' : 'PUT',
      sampleId == null
          ? '/nutrition/food-samples'
          : '/nutrition/food-samples/$sampleId',
      body: body,
    );
    return _applySaved(data, saved);
  }

  @override
  Future<FoodSampleDay> recordDisposal(int sampleId) async {
    if (_kitchenDay == null) await loadToday();
    final data = _kitchenDay!;
    final saved = await _api.json(
      'POST',
      '/nutrition/food-samples/$sampleId/dispose',
      body: const <String, Object?>{},
    );
    return _applySaved(data, saved);
  }

  FoodSampleDay _applySaved(KitchenDayData day, Object? response) {
    final saved = _sample(response as Map);
    _samples = [saved, ..._samples.where((sample) => sample.id != saved.id)]
      ..sort((a, b) => b.sampledAt.compareTo(a.sampledAt));
    return _buildDay(day);
  }

  /// Món theo bữa; món chỉ một khối ăn ghi nhãn khối (NUT-13).
  static Map<String, List<SampleDish>> _menuOf(KitchenDayData data) {
    final blocksOf = <int, Set<String>>{};
    final byId = <int, Map<Object?, Object?>>{};
    final sessions = <String, List<int>>{};
    for (final menu in KitchenDayData.maps(data.day['menu'])) {
      final session = '${menu['session']}';
      for (final dish in KitchenDayData.maps(menu['dishes'])) {
        final id = KitchenDayData.count(dish['id']);
        byId[id] = dish;
        (blocksOf[id] ??= {}).add('${menu['menuBlock']}');
        final ids = sessions[session] ??= [];
        if (!ids.contains(id)) ids.add(id);
      }
    }
    final ordered = kitchenSessionOrder.where(sessions.containsKey);
    return {
      for (final session in ordered)
        session: [
          for (final id in sessions[session]!)
            SampleDish(
              id: id,
              name: '${byId[id]?['name'] ?? ''}',
              blockLabel: blocksOf[id]!.length == 1
                  ? kitchenBlockLabels[blocksOf[id]!.single]
                  : null,
            ),
        ],
    };
  }

  FoodSample _sample(Map<Object?, Object?> item) {
    final disposableFrom = DateTime.parse('${item['disposableFrom']}');
    final disposal = switch (item['disposalStatus']) {
      'RECORDED' => SampleDisposalStatus.recorded,
      'APPROVED' => SampleDisposalStatus.approved,
      _ => SampleDisposalStatus.none,
    };
    return FoodSample(
      id: KitchenDayData.count(item['id']),
      date: DateTime.parse('${item['date']}'),
      session: '${item['session']}',
      sessionLabel: kitchenSessionLabels['${item['session']}'] ?? '',
      sampledAt: DateTime.parse('${item['sampledAt']}').toLocal(),
      dishes: [
        for (final dish in KitchenDayData.maps(item['dishes']))
          SampleDish(
            id: KitchenDayData.count(dish['id']),
            name: '${dish['name'] ?? ''}',
            weight: '${dish['weight'] ?? ''}',
            container: '${dish['container'] ?? ''}',
            temperature: '${dish['temperature'] ?? ''}',
          ),
      ],
      status: item['status'] == 'APPROVED'
          ? SampleStatus.approved
          : SampleStatus.recorded,
      disposableFrom: disposableFrom.toLocal(),
      disposalStatus: disposal,
      // Chỉ để hiển thị nút "Ghi hủy" (user 25/11: giờ máy chỉ để hiển thị); BE chặn hủy sớm (6062)
      clock: _now,
      note: '${item['note'] ?? ''}',
      disposedAt: switch (item['disposedAt']) {
        final String value => DateTime.parse(value).toLocal(),
        _ => null,
      },
      editable: item['editable'] == true,
    );
  }
}
