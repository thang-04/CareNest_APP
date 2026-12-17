import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/parent/evaluation/domain/evaluation.dart';
import 'package:carenest_app/features/parent/evaluation/presentation/evaluation_labels.dart';

class ParentWeeklyReviews extends StatefulWidget {
  const ParentWeeklyReviews({super.key, required this.comments});

  final List<WeeklyComment> comments;

  @override
  State<ParentWeeklyReviews> createState() => _ParentWeeklyReviewsState();
}

class _ParentWeeklyReviewsState extends State<ParentWeeklyReviews> {
  late WeeklyComment? _open = widget.comments.firstOrNull;
  final _metrics = <WeeklyComment, Future<WeeklyMetrics>>{};

  @override
  Widget build(BuildContext context) {
    if (widget.comments.isEmpty) {
      return const AppEmptyState(
        icon: AppIcons.review,
        title: 'Chưa có nhận xét tuần',
        message: 'Cô gửi nhận xét vào ngày học cuối của mỗi tuần.',
      );
    }
    final theme = Theme.of(context).textTheme;
    return Column(
      spacing: AppSpacing.cardGap,
      children: [
        for (final comment in widget.comments)
          AppCard(
            flush: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  button: true,
                  expanded: _open == comment,
                  child: AppListRow(
                    title: EvaluationLabels.week(
                      comment.weekLabel,
                      comment.from,
                      comment.to,
                    ),
                    subtitle: Text(
                      [
                        if (comment.teacherName.isNotEmpty) comment.teacherName,
                        'gửi ${DateLabels.dayMonth(comment.sentAt)}, ${DateLabels.time24(comment.sentAt)}',
                      ].join(' · '),
                    ),
                    trailing: RotatedBox(
                      quarterTurns: _open == comment ? 2 : 0,
                      child: const Icon(AppIcons.chevronDown),
                    ),
                    onTap: () => setState(
                      () => _open = _open == comment ? null : comment,
                    ),
                  ),
                ),
                if (_open == comment)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.space4,
                      0,
                      AppSpacing.space4,
                      AppSpacing.space4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(),
                        // Chưa có số liệu tuần từ BE ⇒ chỉ hiện nội dung nhận xét
                        if (comment.loadMetrics != null)
                          FutureBuilder<WeeklyMetrics>(
                            future: comment.loadMetrics == null
                                ? null
                                : _metrics.putIfAbsent(
                                    comment,
                                    comment.loadMetrics!,
                                  ),
                            builder: (context, snapshot) {
                              if (snapshot.hasError) {
                                return Column(
                                  children: [
                                    const Text('Chưa tải được số liệu tuần'),
                                    AppLinkButton(
                                      label: 'Thử lại',
                                      onPressed: () => setState(
                                        () => _metrics.remove(comment),
                                      ),
                                    ),
                                  ],
                                );
                              }
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const LinearProgressIndicator(
                                  semanticsLabel: 'Đang tải số liệu tuần',
                                );
                              }
                              final data = snapshot.data;
                              return AppDividedColumn(
                                children: [
                                  _MetricRow(
                                    'Đi học',
                                    data == null
                                        ? '—'
                                        : '${data.presentDays}/${data.schoolDays} ngày',
                                  ),
                                  _MetricRow(
                                    'Mục tiêu đạt',
                                    data == null || data.goalsTotal == 0
                                        ? '—'
                                        : '${data.goalsMet}/${data.goalsTotal}',
                                  ),
                                  _MetricRow(
                                    'Cờ bé ngoan',
                                    data == null
                                        ? '—'
                                        : data.weeklyTicket
                                        ? '${data.flagCount} · có phiếu tuần'
                                        : '${data.flagCount}',
                                  ),
                                  _MetricRow(
                                    'Ăn hết suất trưa',
                                    data == null || data.lunchDays == 0
                                        ? '—'
                                        : '${data.lunchFinished}/${data.lunchDays} ngày',
                                  ),
                                ],
                              );
                            },
                          ),
                        const Divider(),
                        const SizedBox(height: AppSpacing.space2),
                        Text('Nhận xét tuần', style: theme.titleSmall),
                        for (final paragraph in comment.paragraphs) ...[
                          const SizedBox(height: AppSpacing.space2),
                          Text(paragraph, style: theme.bodyLarge),
                        ],
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.space2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              style: theme.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: AppSpacing.space3),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
