import 'package:flutter/material.dart';

import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:carenest_app/core/utils/date_labels.dart';

Future<void> showMobileDevClock(
  BuildContext context,
  MobileDevClock clock,
) async {
  var date = DateUtils.dateOnly(clock.vietnamTime);
  var time = TimeOfDay.fromDateTime(clock.vietnamTime);
  final apply = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: const Text('Dev Mode — giả lập ngày giờ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(clock.active ? 'Đang giả lập' : 'Đang dùng giờ thật'),
            const Text('Giờ Việt Nam'),
            TextButton(
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime(2100, 12, 31),
                );
                if (context.mounted && picked != null) {
                  setState(() => date = picked);
                }
              },
              child: Text('Ngày ${DateLabels.date(date)}'),
            ),
            TextButton(
              onPressed: () async {
                final picked = await showTimePicker(
                  context: context,
                  initialTime: time,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(alwaysUse24HourFormat: true),
                    child: child!,
                  ),
                );
                if (context.mounted && picked != null) {
                  setState(() => time = picked);
                }
              },
              child: Text('Giờ ${time.format(context)}'),
            ),
          ],
        ),
        actions: [
          if (clock.active)
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Về giờ thật'),
            ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Đóng'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Áp dụng'),
          ),
        ],
      ),
    ),
  );
  if (!context.mounted) return;
  if (apply == true) {
    clock.simulate(date, hour: time.hour, minute: time.minute);
  } else if (apply == false) {
    clock.reset();
  }
}
