import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_button.dart';

/// Mở sheet chọn giờ bằng hai cột cuộn Giờ / Phút; trả `HH:mm` hoặc null khi đóng.
Future<String?> showTimeWheelSheet(
  BuildContext context, {
  required String title,
  String? initial,
}) {
  final parts = initial?.split(':');
  final now = TimeOfDay.now();
  final hour = int.tryParse(parts?.first ?? '') ?? now.hour;
  final minute = int.tryParse(parts?.last ?? '') ?? now.minute;
  return showAppBottomSheet<String>(
    context: context,
    title: title,
    builder: (sheetContext) => TimeWheelPicker(
      initialHour: hour,
      initialMinute: minute,
      onDone: (value) => Navigator.of(sheetContext).pop(value),
    ),
  );
}

class TimeWheelPicker extends StatefulWidget {
  const TimeWheelPicker({
    super.key,
    required this.initialHour,
    required this.initialMinute,
    required this.onDone,
  });

  final int initialHour;
  final int initialMinute;
  final ValueChanged<String> onDone;

  @override
  State<TimeWheelPicker> createState() => _TimeWheelPickerState();
}

class _TimeWheelPickerState extends State<TimeWheelPicker> {
  late int _hour = widget.initialHour.clamp(0, 23);
  late int _minute = widget.initialMinute.clamp(0, 59);

  String get _value =>
      '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final label in const ['Giờ', 'Phút'])
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(color: AppColors.textMuted),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.space2),
        SizedBox(
          height: AppSizes.chartHeight,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Dải nền đánh dấu hàng đang chọn
              Container(
                height: AppSizes.minimumTapTarget,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _Wheel(
                      label: 'Giờ',
                      count: 24,
                      initial: _hour,
                      onChanged: (v) => setState(() => _hour = v),
                    ),
                  ),
                  Text(':', style: Theme.of(context).textTheme.headlineSmall),
                  Expanded(
                    child: _Wheel(
                      label: 'Phút',
                      count: 60,
                      initial: _minute,
                      onChanged: (v) => setState(() => _minute = v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space4),
        AppButton(
          label: 'Chọn $_value',
          expand: true,
          onPressed: () => widget.onDone(_value),
        ),
      ],
    );
  }
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.label,
    required this.count,
    required this.initial,
    required this.onChanged,
  });

  final String label;
  final int count;
  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> {
  late final _controller = FixedExtentScrollController(
    initialItem: widget.initial,
  );
  late int _selected = widget.initial;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: '${widget.label}: $_selected',
      child: ListWheelScrollView.useDelegate(
        controller: _controller,
        itemExtent: AppSizes.minimumTapTarget,
        physics: const FixedExtentScrollPhysics(),
        perspective: 0.003,
        diameterRatio: 1.6,
        onSelectedItemChanged: (index) {
          final value = index % widget.count;
          setState(() => _selected = value);
          widget.onChanged(value);
        },
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var i = 0; i < widget.count; i++)
              Center(
                child: Text(
                  i.toString().padLeft(2, '0'),
                  style: i == _selected
                      ? textTheme.headlineSmall
                      : textTheme.titleLarge?.copyWith(
                          color: AppColors.textMuted,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
