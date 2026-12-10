import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:carenest_app/core/constants/app_icons.dart';
import 'package:carenest_app/core/constants/colors.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/layouts/app_bottom_dock.dart';
import 'package:carenest_app/core/utils/date_labels.dart';
import 'package:carenest_app/core/widgets/app_banner.dart';
import 'package:carenest_app/core/widgets/app_bottom_sheet.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/core/widgets/app_card.dart';
import 'package:carenest_app/core/widgets/app_list_row.dart';
import 'package:carenest_app/core/widgets/app_skeleton.dart';
import 'package:carenest_app/core/widgets/app_state_view.dart';
import 'package:carenest_app/core/widgets/app_text_field.dart';
import 'package:carenest_app/features/teacher/pickup/data/fake_pickup_source.dart';
import 'package:carenest_app/features/teacher/pickup/domain/pickup.dart';

Future<bool> _openDialer(String phone) async {
  try {
    return await launchUrl(Uri(scheme: 'tel', path: phone));
  } on PlatformException {
    return false;
  }
}

/// Trả trẻ một bé — mockup T06, field theo BE `PickupChildResponse` / `PickupRequest` (PCK-02):
/// GV so người đón với ảnh phụ huynh trên hồ sơ. Khớp ⇒ "Trả trẻ" (PHOTO_MATCH). Không khớp hoặc
/// chưa có ảnh ⇒ gọi phụ huynh rồi ghi nội dung cuộc gọi: trả (PHONE_CONFIRMED) hoặc không trả
/// (PHONE_DECLINED). Giờ trả lấy giờ hiện tại; BE ghi người đón và báo phụ huynh (PCK-04).
class PickupVerifyScreen extends StatefulWidget {
  const PickupVerifyScreen({
    super.key,
    required this.childId,
    required this.onDone,
    this.source,
    this.callMode = false,
  });

  /// true ⇒ mở từ "Gọi phụ huynh": chỉ gọi và ghi kết quả cuộc gọi (không so ảnh).
  final bool callMode;
  final String childId;
  final VoidCallback onDone;
  final PickupSource? source;

  @override
  State<PickupVerifyScreen> createState() => _PickupVerifyScreenState();
}

class _PickupVerifyScreenState extends State<PickupVerifyScreen> {
  late final PickupSource _source = widget.source ?? FakePickupSource.shared;
  PickupChild? _child;
  Object? _error;
  bool _saving = false;
  String? _saveError;
  String? _callError;
  int? _selectedGuardianPosition;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final child = await _source.loadChild(widget.childId);
      if (mounted) {
        setState(() {
          _child = child;
          final guardiansWithPhoto = child.guardians
              .where((guardian) => guardian.photoUrl != null)
              .toList();
          _selectedGuardianPosition = guardiansWithPhoto.length == 1
              ? guardiansWithPhoto.single.position
              : null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error);
    }
  }

  /// "Lần trước (16:20): Gọi phụ huynh – không trả. `ghi chú`" — từ attempts BE trả.
  static String _lastFailure(PickupRow row) {
    final last = row.attempts.lastWhere((a) => !a.verification.handedOver);
    final at = last.recordedAt == null
        ? ''
        : ' (${DateLabels.time24(last.recordedAt!)})';
    return 'Lần trước$at: ${last.verification.label}. ${last.note ?? ''}'
        .trim();
  }

  Future<void> _submit(PickupRequest request) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await _source.record(request);
      if (!mounted) return;
      widget.onDone();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = loadFailureMessage(error);
      });
    }
  }

  /// Mở trình quay số của máy; không gọi được (máy tính bảng không SIM…) ⇒ báo và hiện số để gọi tay.
  Future<void> _call(PickupGuardian guardian) async {
    setState(() => _callError = null);
    final opened = await _openDialer(guardian.phone);
    if (!opened && mounted) {
      setState(
        () => _callError =
            'Không mở được trình gọi. Gọi tay số ${guardian.phone}.',
      );
    }
  }

  void _handOver(PickupGuardian guardian) => _submit(
    PickupRequest(
      childId: widget.childId,
      verification: PickupVerification.photoMatch,
      guardianPosition: guardian.position,
    ),
  );

  Future<void> _recordCall([PickupGuardian? guardian]) async {
    final result = await showAppBottomSheet<(PickupVerification, String)>(
      context: context,
      title: 'Ghi kết quả gọi phụ huynh',
      builder: (_) => _CallOutcomeForm(guardian: guardian),
    );
    if (result == null || !mounted) return;
    final (verification, note) = result;
    await _submit(
      PickupRequest(
        childId: widget.childId,
        verification: verification,
        note: note,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final child = _child;
    final textTheme = Theme.of(context).textTheme;
    final selectedGuardian = child?.guardians
        .where((guardian) => guardian.position == _selectedGuardianPosition)
        .firstOrNull;
    final photoMatch = !widget.callMode && selectedGuardian?.photoUrl != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.callMode ? 'Gọi phụ huynh' : 'Trả trẻ'),
      ),
      bottomNavigationBar:
          child?.row.status == PickupStatus.waiting &&
              child!.guardians.isNotEmpty
          ? AppBottomDock(
              children: [
                if (_saveError case final error?)
                  AppBanner(kind: AppBannerKind.danger, message: error),
                AppButton(
                  label: photoMatch ? 'Trả trẻ' : 'Xác nhận qua điện thoại',
                  icon: photoMatch ? AppIcons.walk : AppIcons.call,
                  expand: true,
                  isLoading: _saving,
                  onPressed: _saving
                      ? null
                      : photoMatch
                      ? () => _handOver(selectedGuardian!)
                      : _recordCall,
                ),
              ],
            )
          : null,
      body: _error != null
          ? Center(
              child: AppErrorState(
                title: 'Chưa tải được thông tin bé',
                message: loadFailureMessage(_error),
                onRetry: _load,
              ),
            )
          : child == null
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.pagePadding),
              child: AppSkeletonList(rows: 3),
            )
          : child.row.status != PickupStatus.waiting
          ? const Center(
              child: AppEmptyState(
                icon: AppIcons.checkCircle,
                title: 'Không có bé chờ trả',
                message: 'Bé đã được đón hoặc không có mặt hôm nay.',
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.pagePadding),
              children: [
                AppCard(
                  dense: true,
                  child: Row(
                    children: [
                      AppAvatar(
                        childId: child.row.childId,
                        name: child.row.fullName,
                        size: 64,
                      ),
                      const SizedBox(width: AppSpacing.space3),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              child.row.fullName,
                              style: textTheme.titleMedium,
                            ),
                            Text(
                              '${child.className} · chờ đón',
                              style: textTheme.bodyMedium?.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (child.row.attempts
                    .where((a) => !a.verification.handedOver)
                    .isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.space3),
                  AppBanner(
                    kind: AppBannerKind.warning,
                    message: _lastFailure(child.row),
                  ),
                ],
                const SizedBox(height: AppSpacing.space3),
                const AppCard(
                  flush: true,
                  child: AppListRow(
                    leading: Icon(AppIcons.clock),
                    title: 'Giờ trả được ghi khi xác nhận',
                  ),
                ),
                const SizedBox(height: AppSpacing.space4),
                Text('Phụ huynh', style: textTheme.titleSmall),
                const SizedBox(height: AppSpacing.space3),
                if (child.guardians.isEmpty)
                  const AppBanner(
                    kind: AppBannerKind.warning,
                    message:
                        'Hồ sơ bé chưa có phụ huynh. Liên hệ BGH trước khi trả trẻ.',
                  )
                else if (!child.guardians.any((g) => g.photoUrl != null)) ...[
                  const AppBanner(
                    icon: AppIcons.call,
                    message:
                        'Chưa có ảnh đối chiếu. Gọi phụ huynh xác nhận người đón rồi ghi kết quả.',
                  ),
                  const SizedBox(height: AppSpacing.space3),
                ],
                for (final guardian in child.guardians) ...[
                  _GuardianCard(
                    guardian: guardian,
                    source: _source,
                    enabled: !_saving,
                    selected: guardian.position == _selectedGuardianPosition,
                    onTap: widget.callMode || guardian.photoUrl == null
                        ? () => _recordCall(guardian)
                        : () => setState(
                            () => _selectedGuardianPosition = guardian.position,
                          ),
                    onCall: () => _call(guardian),
                  ),
                  const SizedBox(height: AppSpacing.space3),
                ],
                if (photoMatch)
                  AppButton(
                    label: 'Ghi kết quả gọi',
                    icon: AppIcons.call,
                    variant: AppButtonVariant.secondary,
                    expand: true,
                    onPressed: _saving ? null : _recordCall,
                  ),
                if (_callError != null) ...[
                  const SizedBox(height: AppSpacing.space3),
                  AppBanner(kind: AppBannerKind.warning, message: _callError!),
                ],
              ],
            ),
    );
  }
}

/// Ảnh giữ chỗ: bản giả không dùng ảnh người thật; ảnh thật chỉ tải qua URL có auth.
class _Photo extends StatelessWidget {
  const _Photo({super.key, required this.size, this.url, this.source});

  final double size;

  /// URL ảnh có hạn BE trả (`photoUrl`); null/lỗi tải ⇒ icon, GV phải gọi xác nhận (PCK-02).
  final String? url;
  final PickupSource? source;

  @override
  Widget build(BuildContext context) {
    final placeholder = Icon(
      AppIcons.person,
      size: size * 0.55,
      color: AppColors.primary,
    );
    final photoUrl = url;
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: photoUrl == null
          ? placeholder
          : photoUrl.startsWith('http')
          ? Image.network(
              photoUrl,
              fit: BoxFit.cover,
              gaplessPlayback: false,
              errorBuilder: (_, _, _) => placeholder,
            )
          : FutureBuilder(
              future: source?.loadPhoto(photoUrl),
              builder: (context, snapshot) {
                final bytes = snapshot.data;
                return bytes == null
                    ? placeholder
                    : Image.memory(
                        bytes,
                        fit: BoxFit.cover,
                        gaplessPlayback: false,
                        errorBuilder: (_, _, _) => placeholder,
                      );
              },
            ),
    );
  }
}

class _GuardianCard extends StatelessWidget {
  const _GuardianCard({
    required this.guardian,
    required this.source,
    required this.enabled,
    required this.selected,
    required this.onTap,
    required this.onCall,
  });

  final PickupGuardian guardian;
  final PickupSource source;
  final bool enabled;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = guardian.photoUrl != null;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${guardian.relationship.label} ${guardian.fullName}${selected ? ', đã chọn' : ''}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? onTap : null,
        child: AppCard(
          borderColor: selected ? AppColors.primary : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _Photo(
                    key: ValueKey(guardian.photoUrl),
                    size: 96,
                    url: guardian.photoUrl,
                    source: source,
                  ),
                  const SizedBox(width: AppSpacing.space3),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${guardian.relationship.label} – ${guardian.fullName}',
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          guardian.phone,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        if (!hasPhoto)
                          Text(
                            'Chưa có ảnh',
                            style: textTheme.labelMedium?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (selected)
                    const Icon(
                      AppIcons.checkCircle,
                      color: AppColors.primary,
                      size: AppSizes.iconInline,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.space3),
              AppButton(
                label: 'Gọi',
                icon: AppIcons.call,
                variant: AppButtonVariant.secondary,
                small: true,
                expand: true,
                onPressed: enabled ? onCall : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sheet ghi kết quả cuộc gọi: ghi chú bắt buộc ở cả hai lựa chọn (BE `PickupRequest`).
class _CallOutcomeForm extends StatefulWidget {
  const _CallOutcomeForm({this.guardian});

  final PickupGuardian? guardian;

  @override
  State<_CallOutcomeForm> createState() => _CallOutcomeFormState();
}

class _CallOutcomeFormState extends State<_CallOutcomeForm> {
  final _note = TextEditingController();
  String? _error;
  bool _dialFailed = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _finish(PickupVerification verification) {
    final note = _note.text.trim();
    if (note.isEmpty) {
      setState(() => _error = 'Ghi nội dung cuộc gọi với phụ huynh.');
      return;
    }
    Navigator.of(context).pop((verification, note));
  }

  Future<void> _call(String phone) async {
    final opened = await _openDialer(phone);
    if (mounted) setState(() => _dialFailed = !opened);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.guardian case final guardian?) ...[
          Text(
            '${guardian.relationship.label} – ${guardian.fullName}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          if (guardian.phone.isNotEmpty) ...[
            Text(guardian.phone),
            const SizedBox(height: AppSpacing.space2),
            AppButton(
              label: 'Gọi phụ huynh',
              icon: AppIcons.call,
              variant: AppButtonVariant.secondary,
              onPressed: () => _call(guardian.phone),
            ),
            if (_dialFailed) ...[
              const SizedBox(height: AppSpacing.space2),
              const AppBanner(
                kind: AppBannerKind.warning,
                message: 'Không mở được trình gọi. Hãy gọi số hiển thị ở trên.',
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.space3),
        ],
        AppTextField(
          label: 'Nội dung cuộc gọi',
          hint: 'Mẹ xác nhận nhờ cô Hoa (hàng xóm) đón',
          controller: _note,
          errorText: _error,
          multiline: true,
          maxLength: 500,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
        const SizedBox(height: AppSpacing.space3),
        AppButton(
          label: 'Trả trẻ',
          expand: true,
          onPressed: () => _finish(PickupVerification.phoneConfirmed),
        ),
        const SizedBox(height: AppSpacing.space2),
        AppButton(
          label: 'Không trả',
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () => _finish(PickupVerification.phoneDeclined),
        ),
      ],
    );
  }
}
