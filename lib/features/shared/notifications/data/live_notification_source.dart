import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/features/shared/account/domain/account_profile.dart';
import 'package:carenest_app/features/shared/notifications/domain/app_notification.dart';

/// Thông báo của tài khoản đang đăng nhập (`/me/notifications`, tin trường `/me/announcements`).
class LiveNotificationSource extends ChangeNotifier
    implements NotificationSource, ValueListenable<int?> {
  LiveNotificationSource(this.api);

  final MobileApi api;
  int _countRevision = 0;
  (int?, int)? _countOwner;
  int? _unreadCount;

  (int?, int) get _owner => (api.session.userId, api.session.generation);
  @override
  int? get value => _owner == _countOwner ? _unreadCount : null;

  void _publishCount(int count, (int?, int) owner, int revision) {
    if (owner != _owner || revision != _countRevision) return;
    final changed = value != count;
    _countOwner = owner;
    _unreadCount = count;
    if (changed) notifyListeners();
  }

  Future<int> refreshUnreadCount() async {
    final owner = _owner;
    final revision = ++_countRevision;
    final feed = await api.json('GET', '/me/notifications?limit=1') as Map;
    final count = (feed['unreadCount'] as num).toInt();
    _publishCount(count, owner, revision);
    return value ?? count;
  }

  @override
  Future<NotificationFeed> load(AppRole role) async {
    final owner = _owner;
    final revision = ++_countRevision;
    final feed = await api.json('GET', '/me/notifications?limit=100') as Map;
    final items = [
      for (final item in feed['items'] as List? ?? const [])
        _fromJson(item as Map),
    ];
    final count =
        (feed['unreadCount'] as num?)?.toInt() ??
        items.where((item) => item.unread).length;
    _publishCount(count, owner, revision);
    return NotificationFeed(items: items, unreadCount: count);
  }

  @override
  Future<AppNotification?> loadDetail(AppRole role, String id) async {
    try {
      final notification =
          await api.json('GET', '/me/notifications/$id') as Map;
      final announcementId = notification['announcementId'];
      // Bản trong danh sách là tóm tắt; tin của trường lấy toàn văn, người gửi, tệp
      final announcement = announcementId == null
          ? null
          : await api.json('GET', '/me/announcements/$announcementId') as Map;
      return _fromJson({
        ...notification,
        ...?announcement,
        'id': id,
        'readAt': notification['readAt'],
      });
    } on ApiFailure catch (failure) {
      if (failure.status == 403 || failure.status == 404) return null;
      rethrow;
    }
  }

  @override
  Future<void> markRead(String id) async {
    await api.json('POST', '/me/notifications/$id/read');
    if (hasListeners) {
      try {
        await refreshUnreadCount();
      } catch (_) {
        // Đã lưu trạng thái đọc. Lần làm mới danh sách sẽ tải lại số đếm.
      }
    }
  }

  @override
  Future<int> markAllRead() async {
    final owner = _owner;
    final result = await api.json('POST', '/me/notifications/read-all') as Map?;
    final count = (result?['unreadCount'] as num?)?.toInt() ?? 0;
    if (owner == _owner) _publishCount(count, owner, ++_countRevision);
    return count;
  }

  @override
  Future<Uint8List> loadAttachment(NotificationAttachment file) =>
      api.binary('/announcement-attachments/${file.id}/content');

  @override
  Future<void> saveAttachment(NotificationAttachment file) async {
    final data = await loadAttachment(file);
    await const MethodChannel('carenest/files').invokeMethod<void>('save', {
      'name': file.fileName,
      'type': file.contentType,
      'bytes': data,
    });
  }

  static AppNotification _fromJson(Map json) => AppNotification(
    id: '${json['id']}',
    kind: _kindOf(json['type']?.toString()),
    type: json['type']?.toString(),
    childId: json['childId']?.toString(),
    link: json['link']?.toString(),
    title: json['title']?.toString() ?? '',
    body: json['body']?.toString(),
    typeLabel: json['typeLabel']?.toString(),
    sender: json['senderName']?.toString(),
    sentAt:
        DateTime.tryParse(
          (json['sentAt'] ?? json['createdAt'])?.toString() ?? '',
        )?.toLocal() ??
        DateTime.now(),
    attachments: [
      for (final file in json['attachments'] as List? ?? const [])
        NotificationAttachment(
          id: '${(file as Map)['id']}',
          fileName: file['fileName']?.toString() ?? 'Tệp',
          contentType: file['contentType']?.toString(),
        ),
    ],
    unread: json.containsKey('readAt') && json['readAt'] == null,
  );

  /// Mã loại BE ⇒ chỉ chọn icon; nhãn hiển thị vẫn là `typeLabel` BE trả.
  static NotificationKind _kindOf(String? type) => switch (type ?? '') {
    final t when t.startsWith('EDU_') => NotificationKind.approval,
    final t when t.contains('HEALTH') || t.startsWith('CHILD_TB') =>
      NotificationKind.health,
    'MENU_PUBLISHED' || 'MENU_CHANGED' => NotificationKind.menu,
    final t when t.startsWith('LEAVE_') => NotificationKind.leave,
    final t when t.startsWith('ATTENDANCE_') || t == 'CHILD_PICKED_UP' =>
      NotificationKind.attendance,
    'CUTOFF_CHANGED' => NotificationKind.schedule,
    final t when t.startsWith('MEAL_') => NotificationKind.meal,
    final t
        when t.contains('EVALUATION') ||
            t.startsWith('ASSESSMENT_') ||
            t == 'WEEKLY_COMMENT_SENT' =>
      NotificationKind.review,
    _ => NotificationKind.general,
  };
}
