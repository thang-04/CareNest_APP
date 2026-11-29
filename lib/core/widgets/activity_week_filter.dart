import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_day_strip.dart';

class ActivityWeekFilter extends StatelessWidget {
  const ActivityWeekFilter({
    super.key,
    required this.selected,
    required this.onChanged,
    this.label = 'Hoạt động tuần',
  });
  final DateTime selected;
  final String label;
  final ValueChanged<DateTime> onChanged;
  DateTime _offset(DateTime date, int days) =>
      DateTime(date.year, date.month, date.day + days);

  String _weekLabel(DateTime monday) {
    final friday = _offset(monday, 4);
    final start = monday.month == friday.month
        ? '${monday.day}'
        : DateLabels.dayMonth(monday);
    return '$label · $start–${DateLabels.dayMonth(friday)}';
  }

  @override
  Widget build(BuildContext context) {
    final monday = mondayOf(selected);
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        AppCard(
          dense: true,
          child: Row(
            children: [
              IconButton(
                tooltip: 'Tuần trước',
                onPressed: () => onChanged(_offset(monday, -7)),
                icon: const Icon(AppIcons.back),
              ),
              Expanded(
                child: Row(
                  children: [
                    const Icon(
                      AppIcons.review,
                      size: AppSizes.iconTile,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: AppSpacing.space2),
                    Expanded(
                      child: Text(
                        _weekLabel(monday),
                        style: textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Tuần sau',
                onPressed: () => onChanged(_offset(monday, 7)),
                icon: const Icon(AppIcons.chevronRight),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space3),
        AppDayStrip(
          days: [for (var i = 0; i < 5; i++) _offset(monday, i)],
          selected: selected,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
