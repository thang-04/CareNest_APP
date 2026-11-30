import 'dart:async';

import 'package:flutter/material.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/layouts/app_bottom_dock.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_segmented.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_status_badge.dart';
import 'package:carenest_app/features/kitchen/food_samples/data/fake_food_sample_source.dart';
import 'package:carenest_app/features/kitchen/food_samples/domain/food_samples.dart';
import 'package:carenest_app/features/kitchen/food_samples/presentation/food_samples_status.dart';
import 'package:carenest_app/features/kitchen/food_samples/presentation/widgets/food_sample_widgets.dart';

typedef _FormKey = (String, int?);

class FoodSamplesScreen extends StatefulWidget {
  const FoodSamplesScreen({
    super.key,
    this.source,
    this.openDisposal = false,
    this.clockChanges,
  });

  final FoodSampleSource? source;
  final bool openDisposal;
  final Listenable? clockChanges;

  @override
  State<FoodSamplesScreen> createState() => _FoodSamplesScreenState();
}

class _FoodSamplesScreenState extends State<FoodSamplesScreen>
    with WidgetsBindingObserver {
  static const _disposalTab = 'DISPOSAL';
  static const _saveError = 'Chưa lưu được mẫu. Kiểm tra mạng rồi lưu lại.';
  static const _disposeError =
      'Chưa ghi được hủy mẫu. Kiểm tra mạng rồi thử lại.';

  late final FoodSampleSource _source =
      widget.source ?? FakeFoodSampleSource.shared;
  late String _selected = widget.openDisposal ? _disposalTab : 'LUNCH';
  FoodSampleDay? _day;
  DateTime? _viewDate;
  Future<List<FoodSample>>? _records;

  Object? _loadError;
  bool _loading = false;
  bool _reloadPending = false;
  bool _saving = false;
  int? _disposing;
  Timer? _disposalTimer;
  final _editing = <String, int>{};
  final _forms = <_FormKey, Map<int, DishNoteControllers>>{};
  final _openDish = <_FormKey, int>{};
  final _saveErrors = <_FormKey, String>{};
  final _disposeErrors = <int, String>{};

  bool get _busy => _loading || _saving || _disposing != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.clockChanges?.addListener(_clockChanged);
    unawaited(_reload());
  }

  @override
  void didUpdateWidget(FoodSamplesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clockChanges != widget.clockChanges) {
      oldWidget.clockChanges?.removeListener(_clockChanged);
      widget.clockChanges?.addListener(_clockChanged);
    }
  }

  @override
  void dispose() {
    widget.clockChanges?.removeListener(_clockChanged);
    WidgetsBinding.instance.removeObserver(this);
    _disposalTimer?.cancel();
    for (final form in _forms.values) {
      for (final controllers in form.values) {
        controllers.dispose();
      }
    }
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _clockChanged();
  }

  void _clockChanged() {
    setState(_scheduleDisposal);
    if (_busy) {
      _reloadPending = true;
    } else {
      unawaited(_reload());
    }
  }

  void _reloadIfPending() {
    if (!_reloadPending) return;
    _reloadPending = false;
    unawaited(_reload());
  }

  Future<void> _reload() async {
    if (_busy) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final day = await _source.loadToday();
      if (!mounted) return;
      setState(() => _accept(day));
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        _reloadIfPending();
      }
    }
  }

  void _accept(FoodSampleDay day) {
    if (_day?.date != day.date) {
      for (final key in _forms.keys.toList()) {
        _dropForm(key);
      }
      _editing.clear();
      _disposeErrors.clear();
    }
    if (_selected == 'MORNING' &&
        !day.sessions.any((session) => session.session == 'MORNING')) {
      _selected = 'LUNCH';
    }
    _day = day;
    _scheduleDisposal();
  }

  void _scheduleDisposal() {
    _disposalTimer?.cancel();
    if (_selected != _disposalTab) return;
    Duration? next;
    for (final sample in _day?.toDispose ?? const <FoodSample>[]) {
      if (sample.disposalStatus != SampleDisposalStatus.none) continue;
      final remaining = sample.timeUntilDisposable;
      if (remaining != null &&
          remaining > Duration.zero &&
          (next == null || remaining < next)) {
        next = remaining;
      }
    }
    if (next != null) {
      _disposalTimer = Timer(next, () {
        if (mounted) setState(_scheduleDisposal);
      });
    }
  }

  void _dropForm(_FormKey key) {
    final form = _forms.remove(key);
    _openDish.remove(key);
    _saveErrors.remove(key);
    if (form == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final controllers in form.values) {
        controllers.dispose();
      }
    });
  }

  Map<int, DishNoteControllers> _formFor(
    _FormKey key,
    List<SampleDish> dishes,
    FoodSampleDay day,
  ) {
    final form = _forms.putIfAbsent(key, () => {});
    SampleDish? latest;
    if (key.$2 == null && dishes.any((dish) => !form.containsKey(dish.id))) {
      final recent = [
        ...day.recentSamples,
        for (final session in day.sessions) ...session.samples,
        ...day.toDispose,
      ]..sort((a, b) => b.sampledAt.compareTo(a.sampledAt));
      latest = recent
          .expand((sample) => sample.dishes)
          .where(
            (dish) => dish.container.isNotEmpty || dish.temperature.isNotEmpty,
          )
          .firstOrNull;
    }
    return {
      for (final dish in dishes)
        dish.id: form.putIfAbsent(
          dish.id,
          () => DishNoteControllers(
            key.$2 != null
                ? dish
                : SampleDish(
                    id: dish.id,
                    name: dish.name,
                    container: latest?.container ?? '',
                    temperature: latest?.temperature ?? '',
                  ),
          ),
        ),
    };
  }

  Future<void> _save(_FormKey key, Map<int, DishNoteControllers> form) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveErrors.remove(key);
    });
    try {
      final day = await _source.saveSample(
        session: key.$1,
        sampleId: key.$2,
        dishes: [
          for (final entry in form.entries) entry.value.input(entry.key),
        ],
      );
      if (!mounted) return;
      setState(() {
        _editing.remove(key.$1);
        _dropForm(key);
        _accept(day);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _saveErrors[key] = _writeError(error, _saveError));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _reloadIfPending();
      }
    }
  }

  Future<void> _confirmDispose(FoodSample sample) async {
    if (_busy || !sample.disposableNow) return;
    final confirmed = await showAppBottomSheet<bool>(
      context: context,
      title:
          'Ghi hủy mẫu ${FoodSamplesStatus.pastTitle(sample).toLowerCase()}?',
      builder: (sheetContext) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Hệ thống ghi giờ hủy khi xác nhận. Bản ghi sẽ gửi duyệt trên Web và không thể sửa.',
          ),
          const SizedBox(height: AppSpacing.space4),
          AppButton(
            label: 'Ghi hủy mẫu',
            expand: true,
            onPressed: () => Navigator.of(sheetContext).pop(true),
          ),
          const SizedBox(height: AppSpacing.space2),
          AppButton(
            label: 'Để sau',
            variant: AppButtonVariant.text,
            expand: true,
            onPressed: () => Navigator.of(sheetContext).pop(false),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy || !sample.disposableNow) return;
    setState(() {
      _disposing = sample.id;
      _disposeErrors.remove(sample.id);
    });
    try {
      final day = await _source.recordDisposal(sample.id);
      if (!mounted) return;
      setState(() => _accept(day));
    } catch (error) {
      if (!mounted) return;
      setState(
        () => _disposeErrors[sample.id] = _writeError(error, _disposeError),
      );
    } finally {
      if (mounted) {
        setState(() => _disposing = null);
        _reloadIfPending();
      }
    }
  }

  static String _writeError(Object error, String fallback) => switch (error) {
    ApiFailure(:final status, :final message)
        when status >= 400 && status < 500 =>
      message,
    _ => fallback,
  };

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return Scaffold(
      appBar: AppBar(title: const Text('Sổ lưu mẫu')),
      body: day == null
          ? _loadError == null
                ? const Padding(
                    padding: EdgeInsets.all(AppSpacing.pagePadding),
                    child: AppSkeletonList(rows: 3),
                  )
                : Center(
                    child: AppErrorState(
                      title: 'Chưa tải được sổ lưu mẫu',
                      message: loadFailureMessage(_loadError),
                      onRetry: _reload,
                    ),
                  )
          : _body(day),
    );
  }

  void _selectDate(DateTime date) {
    if (_busy || _day == null) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _viewDate = DateUtils.isSameDay(date, _day!.date) ? null : date;
      _records = _viewDate == null ? null : _source.samplesOn(date);
    });
    if (_viewDate == null) unawaited(_reload());
  }

  Widget _dateFilter(FoodSampleDay day) {
    final date = _viewDate ?? day.date;
    return Column(
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Ngày trước',
              onPressed: _busy
                  ? null
                  : () => _selectDate(DateUtils.addDaysToDate(date, -1)),
              icon: const Icon(AppIcons.back),
            ),
            Expanded(
              child: TextButton.icon(
                icon: const Icon(AppIcons.calendar),
                label: Text(
                  _viewDate == null
                      ? sampleDayLabel(day)
                      : DateLabels.date(date),
                ),
                onPressed: _busy
                    ? null
                    : () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: date,
                          currentDate: day.date,
                          firstDate: DateTime(1900),
                          lastDate: DateTime(2200, 12, 31),
                        );
                        if (mounted && picked != null) _selectDate(picked);
                      },
              ),
            ),
            IconButton(
              tooltip: 'Ngày sau',
              onPressed: _busy
                  ? null
                  : () => _selectDate(DateUtils.addDaysToDate(date, 1)),
              icon: const Icon(AppIcons.chevronRight),
            ),
          ],
        ),
        if (_viewDate != null)
          TextButton(
            onPressed: _busy ? null : () => _selectDate(day.date),
            child: const Text('Về hôm nay'),
          ),
      ],
    );
  }

  Widget _history(FoodSampleDay day, DateTime date) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding,
          ),
          child: _dateFilter(day),
        ),
        Expanded(
          child: FutureBuilder<List<FoodSample>>(
            future: _records,
            builder: (context, snapshot) => ListView(
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              children: [
                if (snapshot.connectionState == ConnectionState.waiting)
                  const AppSkeletonList(rows: 3)
                else if (snapshot.hasError)
                  AppErrorState(
                    title: 'Chưa tải được sổ lưu mẫu',
                    message: loadFailureMessage(snapshot.error),
                    onRetry: () => _selectDate(date),
                  )
                else if (snapshot.data?.isEmpty ?? true)
                  const AppEmptyState(
                    title: 'Chưa có mẫu đã ghi',
                    message: 'Sổ lưu mẫu chưa có bản ghi cho ngày đã chọn.',
                  )
                else
                  for (final sample in snapshot.requireData)
                    ..._savedCards(
                      SampleSession(
                        session: sample.session,
                        label: sample.sessionLabel,
                        sample: sample,
                        dishes: sample.dishes,
                      ),
                      readOnly: true,
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(FoodSampleDay day) {
    if (_viewDate case final date?) return _history(day, date);
    final session = day.sessions
        .where((session) => session.session == _selected)
        .firstOrNull;
    final editingId = _editing[_selected];
    final editing = session?.samples
        .where((sample) => sample.id == editingId && sample.editable)
        .firstOrNull;
    final dishes = [
      for (final dish in session?.dishes ?? const <SampleDish>[])
        editing?.dishes.where((saved) => saved.id == dish.id).firstOrNull ??
            dish,
    ];
    final key = (_selected, editing?.id);
    final form =
        session != null &&
            (editing != null || (session.sample == null && !day.isDayOff)) &&
            dishes.isNotEmpty
        ? _formFor(key, dishes, day)
        : null;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.pagePadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!keyboard) ...[
                _dateFilter(day),
                const SizedBox(height: AppSpacing.space3),
              ],
              AppSegmented<String>(
                segments: [
                  if (day.sessions.any(
                    (session) => session.session == 'MORNING',
                  ))
                    ('MORNING', 'Phụ sáng'),
                  ('LUNCH', 'Bữa trưa'),
                  ('AFTERNOON', 'Bữa xế'),
                  (_disposalTab, 'Cần hủy'),
                ],
                selected: _selected,
                onChanged: (tab) {
                  FocusScope.of(context).unfocus();
                  setState(() {
                    _selected = tab;
                    _scheduleDisposal();
                  });
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              key: ValueKey('sample-tab-$_selected'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              children: [
                if (_loadError != null) ...[
                  AppErrorState(
                    title: 'Chưa làm mới được sổ lưu mẫu',
                    message: loadFailureMessage(_loadError),
                    onRetry: _reload,
                  ),
                  const SizedBox(height: AppSpacing.space3),
                ],
                if (form != null && !session!.mealCountConfirmed)
                  const Text('Chờ hiệu phó chốt suất ăn của bữa này.')
                else if (form != null &&
                    form.values.any((dish) => !dish.complete))
                  const Text(
                    'Nhập đủ khối lượng hoặc thể tích, nhiệt độ và dụng cụ chứa cho tất cả món.',
                  ),
                if (_selected == _disposalTab)
                  ..._disposalCards(day)
                else if (session != null && form != null)
                  ..._editor(key, editing, dishes, form)
                else if (session?.sample != null)
                  ..._savedCards(session!)
                else
                  AppEmptyState(
                    title: day.isDayOff
                        ? 'Hôm nay trường nghỉ'
                        : day.menuPublished
                        ? 'Bữa này không có món lưu mẫu'
                        : 'Thực đơn hôm nay chưa công bố',
                    message: day.isDayOff
                        ? 'Không có bữa nào cần lưu mẫu.'
                        : 'Món xuất hiện theo thực đơn đã công bố của bữa.',
                  ),
              ],
            ),
          ),
        ),
        if (form != null)
          AppBottomDock(
            children: [
              if (_saveErrors[key] case final error? when !keyboard)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (!keyboard)
                Text(
                  editing == null
                      ? 'Giờ lấy mẫu là lúc bấm lưu.'
                      : 'Giờ lấy mẫu giữ ${DateLabels.time24(editing.sampledAt)}.',
                  textAlign: TextAlign.center,
                ),
              AppButton(
                label: editing == null
                    ? 'Lưu mẫu ${_mealName(session!).toLowerCase()}'
                    : 'Lưu thay đổi',
                icon: AppIcons.check,
                expand: true,
                isLoading: _saving,
                loadingLabel: 'Đang lưu…',
                onPressed:
                    _busy ||
                        !session!.mealCountConfirmed ||
                        form.values.any((dish) => !dish.complete)
                    ? null
                    : () => _save(key, form),
              ),
              if (editing != null && !keyboard)
                AppButton(
                  label: 'Hủy sửa',
                  variant: AppButtonVariant.text,
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                          _editing.remove(key.$1);
                          _dropForm(key);
                        }),
                ),
            ],
          )
        else if (session?.sample case final sample?
            when session!.otherSamples.isEmpty && sample.editable)
          AppBottomDock(children: [_editButton(session, sample)]),
      ],
    );
  }

  List<Widget> _editor(
    _FormKey key,
    FoodSample? sample,
    List<SampleDish> dishes,
    Map<int, DishNoteControllers> form,
  ) {
    final completed = form.values
        .where((controller) => controller.complete)
        .length;
    final (label, tone) = sample == null
        ? FoodSamplesStatus.notRecorded
        : FoodSamplesStatus.sample(sample.status);
    return [
      AppCard(
        dense: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.space3,
              runSpacing: AppSpacing.space2,
              children: [
                AppStatusBadge(label: label, tone: tone),
                Text('Đã ghi đủ $completed/${dishes.length} món'),
              ],
            ),
            const SizedBox(height: AppSpacing.space3),
            LinearProgressIndicator(
              value: completed / dishes.length,
              semanticsLabel: 'Tiến độ nhập món',
            ),
            if (sample == null) ...[
              const SizedBox(height: AppSpacing.space2),
              const Text('Ghi lưu mẫu sau khi nấu xong các món của bữa.'),
            ],
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.space3),
      AppCard(
        dense: true,
        child: AppDividedColumn(
          children: [
            for (final dish in dishes) _dishRow(key, dish, form[dish.id]!),
          ],
        ),
      ),
    ];
  }

  Widget _dishRow(
    _FormKey key,
    SampleDish dish,
    DishNoteControllers controllers,
  ) {
    final input = controllers.input(dish.id);
    final expanded = _openDish[key] == dish.id;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: controllers.complete
                ? AppColors.successSoft
                : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: AppListRow(
            key: ValueKey('sample-dish-${dish.id}'),
            horizontalPadding: AppSpacing.space2,
            title: FoodSamplesStatus.dishName(dish),
            subtitle: Text(
              FoodSamplesStatus.dishNote(
                    SampleDish(
                      id: dish.id,
                      name: dish.name,
                      weight: input.weight,
                      container: input.container,
                      temperature: input.temperature,
                    ),
                  ) ??
                  'Chưa nhập',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (controllers.complete)
                  const Icon(
                    AppIcons.checkCircle,
                    size: AppSizes.iconInline,
                    color: AppColors.successText,
                    semanticLabel: 'Đã ghi đủ',
                  ),
                RotatedBox(
                  quarterTurns: expanded ? 2 : 0,
                  child: const Icon(AppIcons.chevronDown),
                ),
              ],
            ),
            onTap: _saving
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() {
                      if (expanded) {
                        _openDish.remove(key);
                      } else {
                        _openDish[key] = dish.id;
                      }
                    });
                  },
          ),
        ),
        if (expanded)
          DishNoteFields(
            key: ValueKey(dish.id),
            controllers: controllers,
            onChanged: (_) => setState(() {}),
          ),
      ],
    );
  }

  List<Widget> _savedCards(SampleSession session, {bool readOnly = false}) => [
    for (final sample in session.samples) ...[
      SampleCardFrame(
        key: ValueKey('sample-${sample.id}'),
        title: _mealName(session),
        badge: FoodSamplesStatus.sample(sample.status),
        subtitle: FoodSamplesStatus.sampled(sample),
        children: [
          Text(FoodSamplesStatus.disposalWindow(sample)),
          for (final dish in sample.dishes) ...[
            const Divider(),
            SampleDishLine(dish: dish),
          ],
          if (!readOnly &&
              session.otherSamples.isNotEmpty &&
              sample.editable) ...[
            const SizedBox(height: AppSpacing.space3),
            _editButton(session, sample),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.space3),
    ],
  ];

  Widget _editButton(SampleSession session, FoodSample sample) => AppButton(
    label: 'Sửa lưu mẫu ${_mealName(session).toLowerCase()}',
    variant: AppButtonVariant.secondary,
    expand: true,
    onPressed: _busy
        ? null
        : () => setState(() {
            final old = _editing[session.session];
            if (old != null && old != sample.id) {
              _dropForm((session.session, old));
            }
            _editing[session.session] = sample.id;
          }),
  );

  static String _mealName(SampleSession session) =>
      FoodSamplesStatus.mealLabel(session.session, session.label);

  List<Widget> _disposalCards(FoodSampleDay day) => [
    if (day.toDispose.isEmpty)
      const AppEmptyState(
        title: 'Không có mẫu cần hủy',
        message: 'Mẫu chưa hoàn tất hủy sẽ xuất hiện ở đây.',
      )
    else ...[
      const Text('Giữ mẫu ít nhất 24 giờ rồi ghi hủy. Duyệt hủy trên Web.'),
      for (final sample in day.toDispose) ...[
        const SizedBox(height: AppSpacing.space3),
        DisposalCard(
          key: ValueKey('disposal-${sample.id}'),
          sample: sample,
          busy: _disposing == sample.id,
          error: _disposeErrors[sample.id],
          onDispose: _busy ? null : () => _confirmDispose(sample),
        ),
      ],
    ],
  ];
}
