import 'package:flutter/material.dart';
import 'package:carenest_app/core/constants/sizes.dart';
import 'package:carenest_app/core/integration/load_failure.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/widgets/app_button.dart';
import 'package:carenest_app/features/parent/parent_home/presentation/selected_child.dart';
import 'package:carenest_app/features/parent/phone_change/data/parent_phone_change_source.dart';

class ParentPhoneChangeScreen extends StatefulWidget {
  const ParentPhoneChangeScreen({super.key, required this.source});
  final ParentPhoneChangeSource source;
  @override
  State<ParentPhoneChangeScreen> createState() => _ParentPhoneChangeState();
}

class _ParentPhoneChangeState extends State<ParentPhoneChangeScreen> {
  final _form = GlobalKey<FormState>();
  final _number = TextEditingController();
  final _reason = TextEditingController();
  late Future<List<PhoneOption>> _options = widget.source.options();
  late String _child = SelectedChild.notifier.value;
  int? _guardian;
  bool _busy = false, _sent = false;
  String? _error;

  @override
  void dispose() {
    _number.dispose();
    _reason.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _options = widget.source.options();
      _number.clear();
      _reason.clear();
    });
  }

  void _select(String child, int? guardian) {
    setState(() {
      _child = child;
      _guardian = guardian;
      _error = null;
      _number.clear();
      _reason.clear();
    });
  }

  Future<void> _submit(PhoneOption option) async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.source.submit(
        option,
        _number.text.trim(),
        _reason.text.trim(),
      );
      if (mounted) setState(() => _sent = true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = loadFailureMessage(error));
      if (error is ApiFailure && error.errorCode == 1139) _reload();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Yêu cầu đổi số điện thoại')),
    body: SafeArea(
      child: FutureBuilder<List<PhoneOption>>(
        future: _options,
        builder: (context, snapshot) {
          if (_sent) {
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.space5),
              children: [
                Text(
                  widget.source is PreviewParentPhoneChangeSource
                      ? 'Đã gửi yêu cầu mẫu trong bản xem thử.'
                      : 'Đã gửi yêu cầu, đang chờ nhà trường duyệt.',
                ),
                const SizedBox(height: AppSpacing.space5),
                AppButton(
                  label: 'Hoàn tất',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(loadFailureMessage(snapshot.error)),
                  TextButton(onPressed: _reload, child: const Text('Tải lại')),
                ],
              ),
            );
          }
          final options = snapshot.data ?? [];
          if (options.isEmpty) {
            return const Center(
              child: Text('Chưa có người đưa đón có thể yêu cầu đổi số.'),
            );
          }
          final children = {
            for (final option in options) option.childId: option.childName,
          };
          final childId = children.containsKey(_child)
              ? _child
              : options.first.childId;
          final guardians = options.where((o) => o.childId == childId).toList();
          final option = guardians.firstWhere(
            (o) => o.guardianId == _guardian,
            orElse: () => guardians.first,
          );
          return Form(
            key: _form,
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.space5),
              children: [
                DropdownButtonFormField<String>(
                  key: ValueKey('child-$childId'),
                  initialValue: childId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Trẻ'),
                  items: [
                    for (final child in children.entries)
                      DropdownMenuItem(
                        value: child.key,
                        child: Text(child.value),
                      ),
                  ],
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) _select(value, null);
                        },
                ),
                const SizedBox(height: AppSpacing.space4),
                DropdownButtonFormField<int>(
                  key: ValueKey('guardian-${option.guardianId}'),
                  initialValue: option.guardianId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Người đưa đón đã đăng ký',
                  ),
                  items: [
                    for (final guardian in guardians)
                      DropdownMenuItem(
                        value: guardian.guardianId,
                        child: Text(guardian.guardianName),
                      ),
                  ],
                  onChanged: _busy ? null : (value) => _select(childId, value),
                ),
                const SizedBox(height: AppSpacing.space3),
                Text(
                  '${option.loginNumber ? "Số đăng nhập" : "Số liên hệ"} hiện tại: ${option.phone}',
                ),
                const SizedBox(height: AppSpacing.space4),
                TextFormField(
                  controller: _number,
                  enabled: !_busy,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Số điện thoại mới',
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Nhập số điện thoại mới'
                      : null,
                ),
                const SizedBox(height: AppSpacing.space3),
                TextFormField(
                  controller: _reason,
                  enabled: !_busy,
                  maxLength: 300,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Lý do đổi số'),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Nhập lý do đổi số'
                      : null,
                ),
                const SizedBox(height: AppSpacing.space3),
                Text(
                  'Hồ sơ sẽ cập nhật: ${option.children.map((child) => child.name).join(", ")}.',
                ),
                const SizedBox(height: AppSpacing.space2),
                Text(
                  option.loginNumber
                      ? 'Khi được duyệt, dùng số mới để đăng nhập. Mật khẩu tạm sẽ được gửi qua SMS đến số mới.'
                      : 'Khi được duyệt, nhà trường dùng số mới để liên hệ khi đón trẻ. Không gửi SMS mật khẩu.',
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.space3),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: AppSpacing.space5),
                AppButton(
                  label: 'Gửi yêu cầu',
                  isLoading: _busy,
                  onPressed: _busy ? null : () => _submit(option),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
