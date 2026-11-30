import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/features/kitchen/meal_photos/data/fake_kitchen_photo_source.dart';
import 'package:carenest_app/features/kitchen/meal_photos/data/image_picker_camera.dart';
import 'package:carenest_app/features/kitchen/meal_photos/domain/kitchen_meal_photos.dart';
import 'package:carenest_app/features/kitchen/meal_photos/presentation/widgets/meal_photo_widgets.dart';

/// Bếp chụp thêm ảnh từng bữa trong khung giờ đã cấu hình.
class MealSamplePhotosScreen extends StatefulWidget {
  const MealSamplePhotosScreen({
    super.key,
    this.source,
    this.camera,
    this.clockChanges,
  });

  final KitchenPhotoSource? source;
  final Listenable? clockChanges;

  /// Mặc định mở app camera của máy (`image_picker`).
  final SamplePhotoCamera? camera;

  @override
  State<MealSamplePhotosScreen> createState() => _MealSamplePhotosScreenState();
}

class _MealSamplePhotosScreenState extends State<MealSamplePhotosScreen>
    with WidgetsBindingObserver {
  late final KitchenPhotoSource _source =
      widget.source ?? FakeKitchenPhotoSource.shared;
  late final SamplePhotoCamera _camera =
      widget.camera ?? ImagePickerSamplePhotoCamera();
  late Future<KitchenPhotoDay> _day;
  Timer? _timer;
  bool _sentNeedsRefresh = false;
  int _generation = 0;
  DateTime? _shownDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.clockChanges?.addListener(_reload);
    _day = _track(_source.loadToday());
  }

  Future<KitchenPhotoDay> _track(Future<KitchenPhotoDay> request) async {
    final generation = ++_generation;
    _timer?.cancel();
    final day = await request;
    if (mounted && generation == _generation) {
      if (_shownDate != day.date) {
        _errors.clear();
        _unsent.clear();
        _shownDate = day.date;
      }
      if (day.refreshAfter case final delay?) _timer = Timer(delay, _reload);
    }
    return day;
  }

  void _reload() {
    setState(() {
      _sentNeedsRefresh = false;
      _day = _track(_source.loadToday());
    });
  }

  @override
  void didUpdateWidget(MealSamplePhotosScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.clockChanges != widget.clockChanges) {
      oldWidget.clockChanges?.removeListener(_reload);
      widget.clockChanges?.addListener(_reload);
      _reload();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reload();
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.clockChanges?.removeListener(_reload);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Bữa đang chụp hoặc đang đăng: khoá nút để không đăng trùng.
  final Set<String> _posting = {};
  final Set<String> _deleting = {};

  /// Lỗi vừa gặp theo bữa: báo ngay trong thẻ bữa.
  final Map<String, String> _errors = {};

  /// Ảnh vừa chụp mà đăng lỗi: giữ lại để đăng lại, không bắt chụp lại (CODING_GUIDE §7.1).
  final Map<String, Uint8List> _unsent = {};

  static const _cameraError =
      'Không mở được camera. Kiểm tra quyền camera rồi thử lại.';
  static const _uploadError =
      'Chưa đăng được ảnh vừa chụp. Kiểm tra mạng rồi đăng lại.';

  /// Lỗi BE (ngoài giờ đăng, ảnh quá lớn…) hiện câu BE; mất mạng hiện câu đăng lại.
  static String _uploadMessage(Object error) => switch (error) {
    ApiFailure(:final message) => message,
    _ => _uploadError,
  };

  Future<void> _deletePhoto(SampleMeal meal, SamplePhoto? photo) async {
    final date = _shownDate;
    final confirmed = await showAppBottomSheet<bool>(
      context: context,
      title: 'Xóa ảnh bữa ăn?',
      builder: (dialog) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            photo == null
                ? 'Bỏ ảnh chưa đăng của ${meal.name.toLowerCase()}?'
                : 'Xóa ảnh ${meal.name.toLowerCase()} đăng lúc ${photo.postedAt}?',
          ),
          const SizedBox(height: AppSpacing.space4),
          AppButton(
            label: 'Xóa ảnh',
            variant: AppButtonVariant.danger,
            onPressed: () => Navigator.pop(dialog, true),
          ),
          const SizedBox(height: AppSpacing.space2),
          AppButton(
            label: 'Giữ ảnh',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.pop(dialog, false),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || date != _shownDate) return;
    if (photo == null) {
      setState(() {
        _unsent.remove(meal.id);
        _errors.remove(meal.id);
      });
      return;
    }
    setState(() => _deleting.add(meal.id));
    try {
      await _source.deletePhoto(photo.id);
      if (!mounted) return;
      _errors.remove(meal.id);
      _reload();
    } catch (error) {
      if (mounted && date == _shownDate) {
        _errors[meal.id] = error is ApiFailure
            ? error.message
            : 'Chưa xóa được ảnh. Vui lòng thử lại.';
      }
    } finally {
      if (mounted) setState(() => _deleting.remove(meal.id));
    }
  }

  Future<void> _takePhoto(SampleMeal meal) async {
    if (meal.atPhotoLimit) return;
    final captureDate = _shownDate;
    if (_posting.contains(meal.id)) return;
    if (!mounted) return;
    setState(() => _posting.add(meal.id));
    final Uint8List? bytes;
    try {
      bytes = await _camera.takePhoto();
    } catch (_) {
      // Bị từ chối quyền hoặc máy không có app camera
      if (!mounted) return;
      setState(() {
        _posting.remove(meal.id);
        _errors[meal.id] = _cameraError;
      });
      return;
    }
    if (!mounted) return;
    if (bytes == null || captureDate != _shownDate) {
      // Bếp huỷ chụp: không đăng, giữ nguyên báo lỗi cũ (nếu có)
      setState(() => _posting.remove(meal.id));
      return;
    }
    await _post(meal, bytes);
  }

  Future<void> _post(SampleMeal meal, Uint8List bytes) async {
    final generation = _generation;
    final date = _shownDate;
    setState(() {
      _posting.add(meal.id);
      _errors.remove(meal.id);
      _unsent.remove(meal.id);
    });
    try {
      final day = await _source.addPhoto(mealId: meal.id, bytes: bytes);
      if (!mounted) return;
      setState(() {
        _posting.remove(meal.id);
        _day = _track(
          generation == _generation ? Future.value(day) : _source.loadToday(),
        );
      });
    } on PhotoRefreshFailure {
      if (!mounted) return;
      setState(() {
        _posting.remove(meal.id);
        if (generation == _generation) {
          _sentNeedsRefresh = true;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _posting.remove(meal.id);
        if (date != _shownDate) return;
        _errors[meal.id] = _uploadMessage(error);
        if (error is ApiFailure && error.errorCode.toString() == '6199') {
          _day = _track(_source.loadToday());
        } else {
          _unsent[meal.id] = bytes;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<KitchenPhotoDay>(
      future: _day,
      builder: (context, snapshot) {
        final day = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Ảnh mẫu bữa ăn'),
            actions: [
              if (day != null && day.campusLabel.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.pagePadding),
                  child: Center(child: _CampusLabel(label: day.campusLabel)),
                ),
            ],
          ),
          body: _body(context, snapshot),
        );
      },
    );
  }

  Widget _body(BuildContext context, AsyncSnapshot<KitchenPhotoDay> snapshot) {
    if (_sentNeedsRefresh || snapshot.hasError) {
      return Center(
        child: AppErrorState(
          title: _sentNeedsRefresh
              ? 'Đã gửi ảnh, chưa tải lại được danh sách'
              : 'Chưa tải được ảnh mẫu',
          message: _sentNeedsRefresh
              ? 'Chọn Thử lại để cập nhật trạng thái bữa ăn.'
              : loadFailureMessage(snapshot.error),
          onRetry: _reload,
        ),
      );
    }
    final day = snapshot.data;
    if (day == null || snapshot.connectionState == ConnectionState.waiting) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.pagePadding),
        child: AppSkeletonList(rows: 3),
      );
    }
    if (day.isDayOff) {
      return const Center(
        child: AppEmptyState(
          title: 'Hôm nay trường nghỉ',
          message: 'Không có bữa nào cần ảnh mẫu.',
        ),
      );
    }
    if (day.meals.isEmpty) {
      return const Center(
        child: AppEmptyState(
          icon: AppIcons.camera,
          title: 'Hôm nay không có bữa cần chụp',
          message: 'Hiệu trưởng chưa cấu hình bữa ăn cho nhóm tuổi nào.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.pagePadding),
      children: [
        _DayProgress(day: day),
        const SizedBox(height: AppSpacing.sectionGap),
        for (final (i, meal) in day.meals.indexed)
          MealTimelineItem(
            status: meal.status,
            isLast: i == day.meals.length - 1,
            child: AbsorbPointer(
              absorbing: _deleting.contains(meal.id),
              child: MealPhotoCard(
                key: ValueKey('meal-card-${meal.name}'),
                meal: meal,
                posting: _posting.contains(meal.id),
                error: _errors[meal.id],
                unsent: _unsent[meal.id],
                loadPhoto: _source.loadPhoto,
                onCapture: () => _takePhoto(meal),
                onDelete: (photo) => _deletePhoto(meal, photo),
                onRetry: () {
                  if (_unsent[meal.id] case final bytes?) _post(meal, bytes);
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Điểm trường của bếp; bếp gắn với một điểm trường nên không đổi được ở đây.
class _CampusLabel extends StatelessWidget {
  const _CampusLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: AppSizes.badgeHeight,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.cardGap),
      alignment: Alignment.center,
      decoration: const ShapeDecoration(
        color: AppColors.surface,
        shape: StadiumBorder(side: BorderSide(color: AppColors.border)),
      ),
      child: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelMedium?.copyWith(color: AppColors.textSecondary),
      ),
    );
  }
}

/// Tiến độ cả ngày: số bữa đã có ảnh trên tổng số bữa.
class _DayProgress extends StatelessWidget {
  const _DayProgress({required this.day});

  final KitchenPhotoDay day;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final total = day.meals.length;
    final done = day.doneMeals;
    return AppCard(
      dense: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Hôm nay · ${DateLabels.weekdayDayMonth(day.date)}',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const SizedBox(height: AppSpacing.space1),
          Text('$done/$total bữa đã có ảnh mẫu', style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.space3),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: AppSpacing.space2,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              color: AppColors.toneGreen,
              backgroundColor: AppColors.track,
            ),
          ),
        ],
      ),
    );
  }
}
