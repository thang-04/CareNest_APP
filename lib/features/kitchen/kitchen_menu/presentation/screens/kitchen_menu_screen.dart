import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_day_strip.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/kitchen/kitchen_menu/data/fake_kitchen_menu_source.dart';
import 'package:carenest_app/features/kitchen/kitchen_menu/domain/kitchen_menu.dart';
import 'package:carenest_app/features/kitchen/meal_photos/presentation/widgets/meal_photo_widgets.dart';

/// Bếp · tab Thực đơn (phương án B, user 25/11): thực đơn đã công bố của ngày đang chọn, món theo
/// bữa × khối (NUT-08, NUT-13). Chỉ xem; đổi ngày trong tuần bằng dải ngày.
class KitchenMenuScreen extends StatefulWidget {
  const KitchenMenuScreen({
    super.key,
    this.source = const FakeKitchenMenuSource(),
    this.photoChanges,
    this.initialDate,
  });

  final KitchenMenuSource source;

  /// Ngày mở sẵn (vd. từ thông báo đổi thực đơn); null ⇒ hôm nay theo máy chủ
  final DateTime? initialDate;
  final Listenable? photoChanges;

  @override
  State<KitchenMenuScreen> createState() => _KitchenMenuScreenState();
}

class _KitchenMenuScreenState extends State<KitchenMenuScreen> {
  /// null ⇒ hôm nay theo máy chủ (lần mở đầu)
  late DateTime? _date = widget.initialDate;
  late Future<KitchenMenuDay> _day = widget.source.loadDay(_date);

  @override
  void initState() {
    super.initState();
    widget.photoChanges?.addListener(_reload);
  }

  @override
  void didUpdateWidget(KitchenMenuScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoChanges != widget.photoChanges) {
      oldWidget.photoChanges?.removeListener(_reload);
      widget.photoChanges?.addListener(_reload);
    }
    if (oldWidget.source != widget.source) _reload();
  }

  @override
  void dispose() {
    widget.photoChanges?.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final future = widget.source.loadDay(_date);
    setState(() {
      _day = future;
    });
    await future.then<void>((_) {}, onError: (Object _) {});
  }

  void _open(DateTime date) => setState(() {
    _date = date;
    _day = widget.source.loadDay(date);
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      bottom: false,
      child: FutureBuilder<KitchenMenuDay>(
        future: _day,
        builder: (context, snapshot) {
          final selected = _date ?? snapshot.data?.date;
          final monday = selected == null ? null : mondayOf(selected);
          final days = [
            if (monday != null)
              for (var i = 0; i < 5; i++)
                DateTime(monday.year, monday.month, monday.day + i),
          ];
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              children: [
                Semantics(
                  header: true,
                  child: Text('Thực đơn', style: textTheme.headlineSmall),
                ),
                const SizedBox(height: AppSpacing.space4),
                if (monday != null) ...[
                  AppCard(
                    dense: true,
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Tuần trước',
                          icon: const Icon(AppIcons.back),
                          onPressed: () => _open(
                            DateTime(monday.year, monday.month, monday.day - 7),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            'Tuần ${DateLabels.dayMonth(monday)} – ${DateLabels.date(days.last)}',
                            textAlign: TextAlign.center,
                            style: textTheme.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Tuần sau',
                          icon: const Icon(AppIcons.chevronRight),
                          onPressed: () => _open(
                            DateTime(monday.year, monday.month, monday.day + 7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.space3),
                  AppDayStrip(
                    days: days,
                    selected: selected!,
                    onChanged: _open,
                  ),
                  const SizedBox(height: AppSpacing.space4),
                ],
                ..._content(context, snapshot),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    AsyncSnapshot<KitchenMenuDay> snapshot,
  ) {
    if (snapshot.hasError) {
      return [
        AppErrorState(
          title: 'Chưa tải được thực đơn',
          message: loadFailureMessage(snapshot.error),
          onRetry: _reload,
        ),
      ];
    }
    final day = snapshot.data;
    if (day == null || snapshot.connectionState == ConnectionState.waiting) {
      return const [AppSkeletonList(rows: 3)];
    }
    if (day.isDayOff) {
      return const [
        AppEmptyState(
          title: 'Ngày nghỉ',
          message: 'Trường không tổ chức ăn ngày này.',
        ),
      ];
    }
    if (!day.published || day.sessions.isEmpty) {
      return const [
        AppEmptyState(
          icon: AppIcons.meal,
          title: 'Thực đơn tuần này chưa công bố',
          message: 'Phó hiệu trưởng phụ trách dinh dưỡng công bố trên Web.',
        ),
      ];
    }
    final textTheme = Theme.of(context).textTheme;
    return [
      if (day.unmatched.isNotEmpty) ...[
        AppCard(
          flush: true,
          child: Material(
            color: AppColors.toneApprovalSoft,
            child: ExpansionTile(
              key: ValueKey(day.date),
              leading: const Icon(
                AppIcons.alertTriangle,
                color: AppColors.toneApprovalText,
              ),
              title: Text(
                'Dị ứng cần đối chiếu',
                style: textTheme.titleSmall?.copyWith(
                  color: AppColors.toneApprovalText,
                ),
              ),
              expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
              childrenPadding: const EdgeInsets.fromLTRB(
                AppSpacing.cardPaddingDense,
                0,
                AppSpacing.cardPaddingDense,
                AppSpacing.cardPaddingDense,
              ),
              children: [
                for (final item in day.unmatched)
                  Text(item, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.space3),
      ],
      for (final session in day.sessions) ...[
        AppCard(
          dense: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(session.label, style: textTheme.titleMedium),
                  ),
                  if (session.hasWarnings) ...[
                    const SizedBox(width: AppSpacing.space2),
                    Flexible(
                      child: Text(
                        'Có trẻ dị ứng',
                        textAlign: TextAlign.end,
                        style: textTheme.labelMedium?.copyWith(
                          color: AppColors.dangerText,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              for (final block in session.blocks) ...[
                const SizedBox(height: AppSpacing.space3),
                Text(
                  block.label,
                  style: textTheme.labelMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.space1),
                for (final dish in block.dishes)
                  if (dish.warnings.isEmpty)
                    Text(dish.name, style: textTheme.bodyMedium)
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(dish.name, style: textTheme.bodyMedium),
                        ),
                        const SizedBox(width: AppSpacing.space2),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              for (final warning in dish.warnings)
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      AppIcons.alertTriangle,
                                      size: AppSizes.iconBadge,
                                      color: AppColors.dangerText,
                                    ),
                                    const SizedBox(width: AppSpacing.space1),
                                    Flexible(
                                      child: Text(
                                        'Chất gây dị ứng: ${warning.allergen} · ${warning.byClass.join(' · ')}',
                                        textAlign: TextAlign.end,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: AppColors.dangerText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
              ],
              if (session.photos.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.space3),
                MealPhotoGrid(
                  mealName: session.label.toLowerCase(),
                  photos: session.photos,
                  loadPhoto: widget.source.loadPhoto,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.space3),
      ],
      if (day.photoLoadFailed)
        AppErrorState(
          title: 'Chưa tải được ảnh bữa ăn',
          message: 'Kéo xuống để tải lại ảnh.',
          onRetry: _reload,
        ),
      Text(
        'Chỉ xem. Số trẻ dị ứng theo khai báo, không theo điểm danh; món không có cảnh báo chưa chắc an toàn.',
        style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
      ),
    ];
  }
}
