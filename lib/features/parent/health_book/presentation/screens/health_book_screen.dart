import 'package:flutter/material.dart';

import 'package:carenest_app/features/parent/school_year/domain/child_school_year.dart';
import 'package:carenest_app/features/parent/school_year/presentation/parent_selected_year.dart';
import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/motion.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_segmented.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/features/parent/health_book/data/fake_health_book_source.dart';
import 'package:carenest_app/features/parent/health_book/domain/health_book.dart';
import 'package:carenest_app/features/parent/health_book/presentation/health_labels.dart';
import 'package:carenest_app/features/parent/health_book/presentation/widgets/health_daily_tab.dart';
import 'package:carenest_app/features/parent/health_book/presentation/widgets/health_exams_tab.dart';
import 'package:carenest_app/features/parent/health_book/presentation/widgets/health_trend_tab.dart';
import 'package:carenest_app/features/parent/health_book/presentation/widgets/health_widgets.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';

enum HealthBookTab { daily, rounds, exams, trend }

/// Phụ huynh mở từ ô Sức khỏe ở Trang chủ.
class HealthBookScreen extends StatefulWidget {
  const HealthBookScreen({
    super.key,
    required this.child,
    this.year,
    this.today,
    this.initialDay,
    required this.onOpenExam,
    this.initialTab = HealthBookTab.daily,
    this.source = const FakeHealthBookSource(),
  });

  final ChildSummary child;

  /// Mở màn Chi tiết đợt khám theo id đợt
  final ValueChanged<String> onOpenExam;
  final HealthBookTab initialTab;
  final HealthBookSource source;

  /// Năm học đang chọn (ô Năm học); null ⇒ khoảng gần đây như trước (Xem thử).
  final ChildSchoolYear? year;
  final DateTime? today;

  /// Ngày mở sẵn ở tab Hằng ngày (từ thông báo); null ⇒ hôm nay.
  final DateTime? initialDay;

  @override
  State<HealthBookScreen> createState() => _HealthBookScreenState();
}

class _HealthBookScreenState extends State<HealthBookScreen> {
  Future<HealthBook>? _book;
  HealthBookTab? _tab;

  Object get _tabStorageId => ('healthBookTab', widget.child.id);

  @override
  void didUpdateWidget(HealthBookScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.child.id != widget.child.id) _tab = null;
    if (oldWidget.child.id != widget.child.id ||
        oldWidget.year?.id != widget.year?.id ||
        oldWidget.source != widget.source) {
      _book = null;
    }
  }

  Future<HealthBook> _loadBook() =>
      widget.source.load(widget.child.id, year: widget.year);

  void _retry() {
    setState(() {
      _book = _loadBook();
    });
  }

  void _showTab(HealthBookTab tab) {
    PageStorage.maybeOf(
      context,
    )?.writeState(context, tab, identifier: _tabStorageId);
    setState(() {
      _tab = tab;
    });
  }

  @override
  Widget build(BuildContext context) {
    final storedTab = PageStorage.maybeOf(
      context,
    )?.readState(context, identifier: _tabStorageId);
    final tab = _tab ?? (storedTab as HealthBookTab?) ?? widget.initialTab;
    return Scaffold(
      appBar: AppBar(title: const Text('Sức khỏe')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.pagePadding),
        children: [
          _ChildLine(child: widget.child),
          const SizedBox(height: AppSpacing.space4),
          AppSegmented<HealthBookTab>(
            segments: const [
              (HealthBookTab.daily, 'Hằng ngày'),
              (HealthBookTab.rounds, 'Kỳ cân đo'),
              (HealthBookTab.exams, 'Đợt khám'),
              (HealthBookTab.trend, 'Xu hướng'),
            ],
            selected: tab,
            onChanged: _showTab,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          if (tab == HealthBookTab.daily)
            _dailyTab()
          else
            FutureBuilder<HealthBook>(
              future: _book ??= _loadBook(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const AppSkeletonList(rows: 4);
                }
                if (snapshot.hasError) {
                  return AppErrorState(
                    title: 'Chưa tải được dữ liệu sức khỏe',
                    message: loadFailureMessage(snapshot.error),
                    onRetry: _retry,
                  );
                }
                final book = snapshot.requireData;
                return switch (tab) {
                  HealthBookTab.rounds => _RoundsTab(
                    rounds: book.rounds,
                    onOpenExams: () => _showTab(HealthBookTab.exams),
                  ),
                  HealthBookTab.exams => HealthExamsTab(
                    exams: book.exams,
                    onOpenExam: widget.onOpenExam,
                  ),
                  HealthBookTab.trend => HealthTrendTab(
                    growth: book.growth,
                    interpretation: book.interpretation,
                  ),
                  HealthBookTab.daily => throw StateError('Tab Hằng ngày'),
                };
              },
            ),
        ],
      ),
    );
  }

  Widget _dailyTab() {
    var today = DateUtils.dateOnly(widget.today ?? DateTime.now());
    final initialDay = switch (widget.initialDay) {
      final day? => DateUtils.dateOnly(day),
      null => null,
    };
    // Ngày máy có thể chậm hơn giờ trường ⇒ ngày BE đã ghi nhận vẫn xem được
    if (initialDay != null && initialDay.isAfter(today)) today = initialDay;
    final year = widget.year;
    final firstDay = year?.startDate ?? DateTime(today.year, 1, 1);
    final lastDay = year != null && year.endDate.isBefore(today)
        ? year.endDate
        : today;
    return HealthDailyTab(
      key: ValueKey((widget.child.id, year?.id, widget.source)),
      childId: widget.child.id,
      source: widget.source,
      firstDay: firstDay,
      lastDay: lastDay,
      initialDay: initialDay,
    );
  }
}

/// Bé đang xem: ảnh chữ cái, họ tên, lớp và tuổi.
class _ChildLine extends StatelessWidget {
  const _ChildLine({required this.child});

  final ChildSummary child;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasYear = ParentYearScope.maybeOf(context) != null;
    return Row(
      children: [
        AppAvatar(childId: child.id, name: child.fullName),
        const SizedBox(width: AppSpacing.space3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(child.fullName, style: textTheme.titleSmall),
                  ),
                  if (hasYear) ...[
                    const SizedBox(width: AppSpacing.space2),
                    const Flexible(
                      flex: 2,
                      child: ParentYearChip(compact: true),
                    ),
                  ],
                ],
              ),
              Text(
                child.classAndAge,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Kỳ cân đo dạng accordion (user 17/11): kỳ mới nhất mở sẵn, chạm để mở hoặc đóng từng kỳ.
class _RoundsTab extends StatefulWidget {
  const _RoundsTab({required this.rounds, required this.onOpenExams});

  final List<MeasurementRound> rounds;
  final VoidCallback onOpenExams;

  @override
  State<_RoundsTab> createState() => _RoundsTabState();
}

class _RoundsTabState extends State<_RoundsTab> {
  late final Set<String> _open = {
    if (widget.rounds.isNotEmpty) widget.rounds.first.id,
  };

  void _toggle(String id) {
    setState(() {
      if (!_open.remove(id)) _open.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HealthSectionHeader(
          title: 'Kỳ cân đo',
          caption: 'Cô giáo cân đo trên lớp, thường 3 tháng một lần.',
        ),
        const SizedBox(height: AppSpacing.space3),
        if (widget.rounds.isEmpty)
          const AppEmptyState(
            icon: AppIcons.heart,
            title: 'Chưa có kết quả cân đo',
            message: 'Kết quả hiện ở đây ngay khi cô giáo lưu số đo trên lớp.',
          ),
        for (final round in widget.rounds) ...[
          _RoundTile(
            round: round,
            open: _open.contains(round.id),
            onToggle: () => _toggle(round.id),
          ),
          const SizedBox(height: AppSpacing.space3),
        ],
        Align(
          alignment: Alignment.centerLeft,
          child: AppLinkButton(
            label: 'Số đo khi khám sức khỏe xem ở tab Đợt khám ›',
            onPressed: widget.onOpenExams,
          ),
        ),
        const SizedBox(height: AppSpacing.space2),
        Text(
          'Kết quả đo do giáo viên công bố, chỉ để theo dõi, không thay thế chẩn đoán y tế.',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _RoundTile extends StatelessWidget {
  const _RoundTile({
    required this.round,
    required this.open,
    required this.onToggle,
  });

  final MeasurementRound round;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final (label, tone) = HealthLabels.bmiLevel(round.bmiLevel);
    final height = HealthLabels.number(round.heightCm);
    final weight = HealthLabels.number(round.weightKg);
    return AppCard(
      flush: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: AppListRow(
              title: round.name,
              // Nhãn BMI dưới dòng số đo để tên kỳ và số đo không bị bẻ dòng
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${DateLabels.date(round.date)} · $height cm · $weight kg',
                  ),
                  const SizedBox(height: AppSpacing.space2),
                  AppStatusBadge(label: label, tone: tone),
                ],
              ),
              trailing: AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.fast,
                child: const Icon(
                  AppIcons.chevronDown,
                  size: AppSizes.iconNavigation,
                  color: AppColors.textMuted,
                ),
              ),
              onTap: onToggle,
            ),
          ),
          if (open)
            Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.cardPaddingDense,
                right: AppSpacing.cardPaddingDense,
                bottom: AppSpacing.cardPaddingDense,
              ),
              child: _RoundDetail(round: round, height: height, weight: weight),
            ),
        ],
      ),
    );
  }
}

class _RoundDetail extends StatelessWidget {
  const _RoundDetail({
    required this.round,
    required this.height,
    required this.weight,
  });

  final MeasurementRound round;
  final String height;
  final String weight;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final (label, tone) = HealthLabels.bmiLevel(round.bmiLevel);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        HealthMetricRow(
          metrics: [
            HealthMetric('Chiều cao', '$height cm'),
            HealthMetric('Cân nặng', '$weight kg'),
            HealthMetric('BMI', HealthLabels.number(round.bmi)),
          ],
        ),
        const SizedBox(height: AppSpacing.space3),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.space2,
          runSpacing: AppSpacing.space2,
          children: [
            Text('BMI theo tuổi', style: textTheme.titleSmall),
            AppStatusBadge(label: label, tone: tone),
          ],
        ),
        if (round.note case final note?) ...[
          const SizedBox(height: AppSpacing.space3),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.cardGap),
              child: Text.rich(
                TextSpan(
                  text: 'Ghi chú của cô: ',
                  style: textTheme.titleSmall,
                  children: [TextSpan(text: note, style: textTheme.bodyLarge)],
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.space3),
        Text(
          'Ngày đo ${DateLabels.date(round.date)} · ${HealthLabels.age(round.ageMonths)} · đã công bố',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
        ),
      ],
    );
  }
}
