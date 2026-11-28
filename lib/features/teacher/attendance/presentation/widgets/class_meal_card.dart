import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/features/teacher/attendance/domain/attendance.dart';

/// Thẻ "Suất ăn của lớp": mỗi bữa một dòng số suất và trạng thái, nhãn như Web (`classMealRows`).
class ClassMealCard extends StatelessWidget {
  const ClassMealCard({super.key, required this.meals, this.unsaved = false});

  final List<ClassMealCount> meals;

  /// Còn thay đổi chưa lưu ⇒ nói rõ số đang thấy là theo bản đã lưu.
  final bool unsaved;

  static (String, AppStatusTone) _status(MealCountStatus status) =>
      switch (status) {
        MealCountStatus.open => ('Đang nhận báo ăn', AppStatusTone.blue),
        MealCountStatus.pending => ('Chờ xác nhận', AppStatusTone.approval),
        MealCountStatus.confirmed => ('Đã xác nhận', AppStatusTone.green),
        MealCountStatus.needsReconfirmation => (
          'Cần xác nhận lại',
          AppStatusTone.red,
        ),
        MealCountStatus.unknown => ('Chưa có thông tin', AppStatusTone.gray),
      };

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final muted = textTheme.bodyMedium?.copyWith(color: AppColors.textMuted);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Suất ăn của lớp', style: textTheme.titleSmall),
          if (meals.isEmpty)
            Text(
              'Chưa có số suất, số suất có sau khi điểm danh.',
              style: muted,
            ),
          for (final meal in meals) ...[
            const SizedBox(height: AppSpacing.space2),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.space2,
              runSpacing: AppSpacing.space1,
              children: [
                Text(
                  '${meal.session.label}: ${meal.servings} suất',
                  style: textTheme.bodyLarge,
                ),
                AppStatusBadge(
                  label: _status(meal.status).$1,
                  tone: _status(meal.status).$2,
                ),
              ],
            ),
          ],
          if (unsaved && meals.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.space2),
            Text('Theo điểm danh đã lưu', style: muted),
          ],
        ],
      ),
    );
  }
}
