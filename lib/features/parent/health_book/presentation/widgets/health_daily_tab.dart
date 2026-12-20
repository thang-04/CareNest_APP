import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_filter_chip.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/parent/health_book/domain/health_book.dart';

class HealthDailyTab extends StatefulWidget {
  const HealthDailyTab({
    super.key,
    required this.childId,
    required this.source,
    required this.firstDay,
    required this.lastDay,
    this.initialDay,
  });

  final String childId;
  final HealthBookSource source;
  final DateTime firstDay;
  final DateTime lastDay;

  /// Ngày mở sẵn; null hoặc ngoài khoảng xem ⇒ [lastDay].
  final DateTime? initialDay;

  @override
  State<HealthDailyTab> createState() => _HealthDailyTabState();
}

class _HealthDailyTabState extends State<HealthDailyTab> {
  late DateTime _date = switch (widget.initialDay) {
    final day?
        when !day.isBefore(widget.firstDay) && !day.isAfter(widget.lastDay) =>
      day,
    _ => widget.lastDay,
  };
  late Future<List<HealthDailyRecord>> _records = _load();

  Future<List<HealthDailyRecord>> _load() =>
      widget.source.loadDailyHealth(widget.childId, _date);

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: widget.firstDay,
      lastDate: widget.lastDay,
      helpText: 'Chọn ngày',
    );
    if (!mounted || picked == null || picked == _date) return;
    setState(() {
      _date = picked;
      _records = _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.firstDay.isAfter(widget.lastDay)) {
      return const AppEmptyState(
        icon: AppIcons.calendarOff,
        title: 'Năm học chưa bắt đầu',
        message: 'Các lần ghi nhận sẽ hiện khi bé đi học.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFilterChip(
          label: 'Ngày ${DateLabels.date(_date)}',
          selected: false,
          onSelected: _pickDate,
        ),
        const SizedBox(height: AppSpacing.space3),
        FutureBuilder<List<HealthDailyRecord>>(
          future: _records,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const AppSkeletonList(rows: 2);
            }
            if (snapshot.hasError) {
              return AppErrorState(
                title: 'Chưa tải được sức khỏe trong ngày',
                message: loadFailureMessage(snapshot.error),
                onRetry: () => setState(() {
                  _records = _load();
                }),
              );
            }
            final records = snapshot.data ?? const [];
            if (records.isEmpty) {
              return const AppEmptyState(
                icon: AppIcons.calendarOff,
                title: 'Chưa có lần ghi nhận',
                message: 'Lần kiểm tra đã lưu sẽ hiển thị tại đây.',
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final record in records) ...[
                  _DailyRecordCard(record: record),
                  const SizedBox(height: AppSpacing.cardGap),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _DailyRecordCard extends StatelessWidget {
  const _DailyRecordCard({required this.record});

  final HealthDailyRecord record;

  @override
  Widget build(BuildContext context) {
    final temp = record.temperature;
    final referral = record.referral;
    final escort = [
      referral?.escort,
      referral?.escortPhone,
    ].nonNulls.where((text) => text.isNotEmpty).join(' · ');
    final lines = [
      if (record.symptoms.isNotEmpty)
        'Triệu chứng: ${record.symptoms.map((symptom) => symptom.label).join(', ')}',
      if (record.actions.isNotEmpty)
        'Xử trí: ${record.actions.map((action) => action.label).join(', ')}',
      if (referral?.place case final place? when place.isNotEmpty)
        'Nơi chuyển đến: $place',
      if (referral?.time case final time? when time.isNotEmpty)
        'Giờ chuyển: $time',
      if (escort.isNotEmpty) 'Người đi cùng: $escort',
      if (record.note case final note?) 'Ghi chú: $note',
      if (record.recordedByName case final name?) 'Người ghi: $name',
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.space3,
            runSpacing: AppSpacing.space1,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (record.recordedAt case final at?)
                Text(
                  DateLabels.time24(at),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              Text(
                temp == null
                    ? 'Chưa đo thân nhiệt'
                    : '${temp.toStringAsFixed(1).replaceAll('.', ',')} °C',
              ),
            ],
          ),
          for (final line in lines) ...[
            const SizedBox(height: AppSpacing.space1),
            Text(line),
          ],
        ],
      ),
    );
  }
}
