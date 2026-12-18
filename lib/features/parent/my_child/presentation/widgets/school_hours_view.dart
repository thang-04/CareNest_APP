import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_stat_tile.dart';
import 'package:carenest_app/core/widgets/app_timeline.dart';
import 'package:carenest_app/features/parent/my_child/domain/school_hours.dart';

/// Tab "Giờ của trường" (ATT-06): giờ đưa đón, các mốc trong ngày và lịch đổi giờ sắp tới.
class SchoolHoursView extends StatelessWidget {
  const SchoolHoursView({super.key, required this.hours, this.onRequestLeave});

  final SchoolHours hours;

  /// null ⇒ ẩn link xin nghỉ.
  final VoidCallback? onRequestLeave;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final times = hours.times;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hours.upcoming case final change?) ...[
          AppBanner(
            kind: AppBannerKind.warning,
            icon: AppIcons.clock,
            title:
                'Trường đổi giờ từ ${DateLabels.weekdayDate(change.effectiveFrom)}',
            message: times.changesTo(change.times).join('\n'),
          ),
          const SizedBox(height: AppSpacing.space4),
        ],
        AppStatRow(
          tiles: [
            AppStatTile(
              value: '${times.dropoffOpenFrom}–${times.morningCutoff}',
              label: 'Đưa bé đến',
            ),
            AppStatTile(
              value: '${times.pickupStart}–${times.pickupEnd}',
              label: 'Đón bé về',
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        Semantics(
          header: true,
          child: Text('Một ngày ở trường', style: textTheme.titleMedium),
        ),
        Text(switch (hours.effectiveFrom) {
          final from? => 'Áp dụng từ ${DateLabels.date(from)} cho toàn trường',
          null => 'Áp dụng cho toàn trường',
        }, style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
        const SizedBox(height: AppSpacing.space3),
        AppCard(
          dense: true,
          child: AppTimeline(
            entries: [
              for (final item in times.milestones)
                AppTimelineEntry(
                  time: item.time,
                  title: item.title,
                  subtitle: item.note,
                  isLimit: item.isLimit,
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space4),
        AppCard(
          dense: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppCardHeader(
                icon: AppIcons.calendarOff,
                tone: AppStatusTone.orange,
                title: 'Bé nghỉ hôm nay?',
              ),
              const SizedBox(height: AppSpacing.space2),
              Text(
                'Gửi đơn trước ${times.morningCutoff}. '
                'Nếu bé chỉ nghỉ buổi chiều, gửi trước ${times.afternoonStart}.',
                style: textTheme.bodyMedium,
              ),
              if (onRequestLeave != null)
                AppLinkButton(
                  label: 'Xin nghỉ cho bé',
                  onPressed: onRequestLeave,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
