import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/api_dates.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/theme/app_status_colors.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_filter_chip.dart';
import 'package:carenest_app/core/constants/shadows.dart';
import 'package:carenest_app/core/widgets/app_hero_header.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/parent/parent_home/data/fake_parent_home_source.dart';
import 'package:carenest_app/features/parent/parent_home/domain/parent_today.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/selected_child.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/widgets/parent_home_cards.dart';
import 'package:carenest_app/features/parent/school_year/data/fake_child_school_year_source.dart';
import 'package:carenest_app/features/parent/school_year/domain/child_school_year.dart';
import 'package:carenest_app/features/parent/school_year/presentation/parent_selected_year.dart';
import 'package:carenest_app/routing/route_paths.dart';

/// Phụ huynh · Trang chủ — bố cục H (thẻ ví xếp chồng các bé): lời chào → thẻ bé đang chọn + bé khác ló ra → Việc nhanh.
class ParentHomeScreen extends StatefulWidget {
  const ParentHomeScreen({
    super.key,
    this.source,
    this.yearSource = const FakeChildSchoolYearSource(),
    this.devClock,
    this.unreadNotifications,
    this.live = false,
    this.onSwitchToTeacher,
  });

  final ParentHomeSource? source;

  /// Ô Năm học dưới lời chào (user 21/12, như Trang chủ GV); dùng chung năm đang chọn với Bé của tôi.
  final ChildSchoolYearSource yearSource;
  final Listenable? devClock;
  final ValueListenable<int?>? unreadNotifications;

  /// Phiên thật: trang chủ không tải tên hoạt động trong ngày ⇒ ô Hoạt động mời "Xem".
  final bool live;

  /// Tài khoản GV kiêm phụ huynh (AUTH-21) ⇒ nút "Giáo viên" chuyển chế độ; null ⇒ ẩn.
  final VoidCallback? onSwitchToTeacher;

  @override
  State<ParentHomeScreen> createState() => _ParentHomeScreenState();
}

class _ParentHomeScreenState extends State<ParentHomeScreen> {
  late final ParentHomeSource _source = widget.source ?? FakeParentHomeSource();
  List<ChildSummary> _children = const [];
  ParentToday? _today;
  Object? _error;
  bool _loading = true;
  int _requestId = 0;

  /// Năm học theo bé; chưa tải được ⇒ không có ô Năm học, trang hôm nay vẫn dùng bình thường.
  final Map<String, List<ChildSchoolYear>> _years = {};

  String get _childId => SelectedChild.notifier.value;

  ChildSchoolYear? get _year =>
      ParentSelectedYear.of(_childId, _years[_childId] ?? const []);

  @override
  void initState() {
    super.initState();
    SelectedChild.notifier.addListener(_load);
    ParentSelectedYear.changes.addListener(_onYear);
    widget.devClock?.addListener(_load);
    _load();
  }

  @override
  void didUpdateWidget(ParentHomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.devClock == widget.devClock) return;
    oldWidget.devClock?.removeListener(_load);
    widget.devClock?.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    SelectedChild.notifier.removeListener(_load);
    ParentSelectedYear.changes.removeListener(_onYear);
    widget.devClock?.removeListener(_load);
    super.dispose();
  }

  void _onYear() {
    if (mounted) setState(() {});
  }

  Future<void> _loadYears(String childId) async {
    try {
      final years = await widget.yearSource.loadYears(childId);
      if (mounted) setState(() => _years[childId] = years);
    } catch (_) {
      // Kéo để tải lại sẽ thử lại
    }
  }

  Future<void> _load() async {
    _loadYears(_childId);
    // Đổi con giữa chừng ⇒ bỏ kết quả của lần tải cũ
    final requestId = ++_requestId;
    setState(() {
      _loading = _today?.child.id != _childId;
      _error = null;
    });
    try {
      if (_children.isEmpty) _children = await _source.loadChildren();
      final today = await _source.loadToday(_childId);
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _today = today;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  void _pickChild() {
    showAppBottomSheet<void>(
      context: context,
      title: 'Chọn bé',
      builder: (sheetContext) => Column(
        children: [
          for (final child in _children)
            AppSheetOption(
              selected: child.id == _childId,
              leading: AppAvatar(childId: child.id, name: child.fullName),
              onTap: () {
                Navigator.of(sheetContext).pop();
                SelectedChild.notifier.value = child.id;
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    child.fullName,
                    style: Theme.of(sheetContext).textTheme.titleSmall,
                  ),
                  Text(
                    child.classAndCampus,
                    style: Theme.of(sheetContext).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _push(String path) => context.push(RoutePaths.withChild(path, _childId));

  /// Lịch hoạt động của năm cũ mở ở tuần học cuối của năm đó.
  void _openPastActivities(ChildSchoolYear year) => context.push(
    RoutePaths.parentActivitiesOn(_childId, lastWeekday(year.endDate)),
  );

  // Thẻ bé khác ló ra dưới thẻ đang chọn một đoạn này
  static const double _peekOverlap = AppSpacing.space6;

  bool get _hasPeek =>
      !_loading && _error == null && _today != null && _children.length > 1;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final topInset = MediaQuery.paddingOf(context).top;
    final year = _year;
    final page = RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.pagePadding,
          topInset + AppSpacing.space4,
          AppSpacing.pagePadding,
          AppSpacing.space6,
        ),
        children: [
          Row(
            children: [
              Expanded(
                // container: tách lời chào khỏi nút chuông, không gộp thành một câu đọc
                child: Semantics(
                  container: true,
                  header: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Xin chào,',
                        style: textTheme.bodyMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(
                        _today?.greetingName ?? '',
                        style: textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ),
              Semantics(
                container: true,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.buttonSecondary,
                  ),
                  child: IconTheme.merge(
                    data: const IconThemeData(color: AppColors.textPrimary),
                    child: ListenableBuilder(
                      listenable:
                          widget.unreadNotifications ??
                          const AlwaysStoppedAnimation(null),
                      builder: (context, _) => AppHeroBell(
                        unread:
                            widget.unreadNotifications?.value ??
                            _today?.unreadNotifications ??
                            0,
                        onPressed: () =>
                            context.go(RoutePaths.parentNotifications),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Cùng hàng ô Năm học và nút "Phụ huynh" ở Trang chủ GV: chuyển vai trò chỉ ở Trang chủ
          if (year != null || widget.onSwitchToTeacher != null) ...[
            const SizedBox(height: AppSpacing.space3),
            Row(
              children: [
                const Expanded(child: ParentYearChip()),
                if (widget.onSwitchToTeacher case final onSwitch?)
                  AppFilterChip(
                    label: 'Giáo viên',
                    icon: AppIcons.school,
                    selected: false,
                    onSelected: onSwitch,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.space5),
          _buildWallet(),
          // Phần ló được kéo lên ⇒ trừ đúng đoạn đó để khoảng cách tới mục sau vẫn bằng sectionGap
          SizedBox(
            height: _hasPeek
                ? AppSpacing.sectionGap - _peekOverlap
                : AppSpacing.sectionGap,
          ),
          if (year?.status == ChildSchoolYearStatus.planned)
            AppEmptyState(
              icon: AppIcons.calendar,
              title: 'Năm học chưa bắt đầu',
              message:
                  'Thông tin hằng ngày của bé hiện từ ngày ${DateLabels.date(year!.startDate)}.',
            )
          else ...[
            Semantics(
              header: true,
              child: Text(
                year?.readOnly ?? false ? 'Xem lại' : 'Việc nhanh',
                style: textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.space3),
            UtilityGrid(
              items: year != null && year.readOnly
                  ? _reviewItems(year)
                  : _quickItems(),
            ),
          ],
        ],
      ),
    );
    if (year == null) return page;
    return ParentYearScope(
      childId: _childId,
      year: year,
      years: _years[_childId] ?? const [],
      child: page,
    );
  }

  List<UtilityItem> _quickItems() => [
    UtilityItem(
      AppIcons.calendarOff,
      'Xin nghỉ cho bé',
      () => _push(RoutePaths.parentLeaveNew),
      tone: AppStatusTone.orange,
    ),
    UtilityItem(
      AppIcons.image,
      'Lịch hoạt động',
      () => _push(RoutePaths.parentActivities),
      tone: AppStatusTone.blue,
    ),
    UtilityItem(
      AppIcons.menuBook,
      'Thực đơn tuần',
      () => _push(RoutePaths.parentMenu),
      tone: AppStatusTone.green,
    ),
    ..._recordItems(),
  ];

  /// AUTH-03: năm đã đóng chỉ xem, không xin nghỉ; thực đơn ẩn như Trang chủ GV.
  List<UtilityItem> _reviewItems(ChildSchoolYear year) => [
    UtilityItem(
      AppIcons.calendar,
      'Điểm danh & bữa ăn',
      () => _push(RoutePaths.parentAttendance),
      tone: AppStatusTone.green,
    ),
    UtilityItem(
      AppIcons.image,
      'Lịch hoạt động',
      () => _openPastActivities(year),
      tone: AppStatusTone.blue,
    ),
    UtilityItem(
      AppIcons.calendarOff,
      'Đơn xin nghỉ',
      () => _push(RoutePaths.parentLeaveNotices),
      tone: AppStatusTone.orange,
    ),
    ..._recordItems(),
  ];

  List<UtilityItem> _recordItems() => [
    UtilityItem(
      AppIcons.heart,
      'Sức khỏe',
      () => _push(RoutePaths.parentHealthBook),
      tone: AppStatusTone.red,
    ),
    // User 18/11: trang Đánh giá riêng (Ngày | Tuần | Chủ đề | Học kỳ | Cuối năm)
    UtilityItem(
      AppIcons.clipboardCheck,
      'Đánh giá',
      () => _push(RoutePaths.parentEvaluation),
      tone: AppStatusTone.teal,
    ),
    // User 18/11: trang Khen thưởng riêng (Tuần | Tháng | Cuối năm)
    UtilityItem(
      AppIcons.trophy,
      'Khen thưởng',
      () => _push(RoutePaths.parentRewards),
      tone: AppStatusTone.approval,
    ),
  ];

  Widget _buildWallet() {
    if (_loading) return const AppSkeletonCard(lines: 4);
    final today = _today;
    if (_error != null || today == null) {
      return AppErrorState(
        title: 'Chưa tải được thông tin hôm nay',
        message: loadFailureMessage(_error),
        onRetry: _load,
      );
    }
    final others = _children.where((item) => item.id != _childId).toList();
    final year = _year;
    final card = ChildWalletCard(
      today: today,
      reviewYear: year != null && year.readOnly ? year : null,
      onOpenAttendance: () => _push(RoutePaths.parentAttendance),
      onOpenMenu: () => _push(RoutePaths.parentMenu),
      onOpenActivities: () => _push(RoutePaths.parentActivities),
      // Hồ sơ của bé nằm ở tab Bé của tôi (user 18/11) ⇒ chuyển tab, không mở màn con
      onOpenProfile: () => context.go(RoutePaths.parentChild),
      activityNotLoaded: widget.live,
    );
    if (others.isEmpty) return card;
    // Bé khác nằm dưới thẻ đang chọn: vẽ trước, kéo lên, thẻ đang chọn đè lên mép trên
    return Column(
      verticalDirection: VerticalDirection.up,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Transform.translate(
          offset: const Offset(0, -_peekOverlap),
          child: OtherChildrenPeek(
            others: others,
            onSelect: (child) => SelectedChild.notifier.value = child.id,
            onOpenPicker: _pickChild,
          ),
        ),
        card,
      ],
    );
  }
}
