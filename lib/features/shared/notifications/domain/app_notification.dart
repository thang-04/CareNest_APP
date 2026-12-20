import 'package:flutter/foundation.dart';

import 'package:carenest_app/features/shared/account/domain/account_profile.dart';

/// Loại thông báo ⇒ chọn icon; nhãn hiển thị lấy `typeLabel` BE trả.
enum NotificationKind {
  general,
  review,
  leave,
  menu,
  health,
  attendance,
  meal,
  approval,
  schedule,
}

@immutable
class NotificationAttachment {
  const NotificationAttachment({
    required this.id,
    required this.fileName,
    this.contentType,
  });

  final String id;
  final String fileName;
  final String? contentType;

  bool get isImage => contentType?.startsWith('image/') ?? false;
}

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.kind,
    required this.title,
    required this.sentAt,
    this.sender,
    this.body,
    this.typeLabel,
    this.tag,
    this.hasPhoto = false,
    this.actionLabel,
    this.attachments = const [],
    this.unread = false,
    this.type,
    this.childId,
    this.link,
  });

  final String id;
  final NotificationKind kind;
  final String title;
  final DateTime sentAt;

  /// Người gửi rút gọn ("Cô Hà"); null với thông báo hệ thống.
  final String? sender;
  final String? body;

  /// Nhóm loại do BE đặt tên (cùng nhãn badge với web), vd. "Thông báo của trường".
  final String? typeLabel;

  /// Ngữ cảnh, vd. "Bé Nguyễn Minh Anh · Mầm 3A".
  final String? tag;
  final bool hasPhoto;

  /// Lối mở màn liên quan, vd. "Xem đánh giá của bé".
  final String? actionLabel;
  final List<NotificationAttachment> attachments;
  final bool unread;

  /// Mã BE `NotificationType` (vd. `LEAVE_REQUEST_CHANGED`) để mở đúng màn; null với dữ liệu giả cũ.
  final String? type;

  /// Bé của thông báo (BE `childId`) để mở màn của bé; null với thông báo chung.
  final String? childId;

  /// Đường dẫn BE gửi kèm (đường dẫn Web); App chỉ đọc tham số an toàn như `date`.
  final String? link;

  AppNotification markRead() => AppNotification(
    id: id,
    kind: kind,
    title: title,
    sentAt: sentAt,
    sender: sender,
    body: body,
    typeLabel: typeLabel,
    tag: tag,
    hasPhoto: hasPhoto,
    actionLabel: actionLabel,
    attachments: attachments,
    type: type,
    childId: childId,
  );
}

class NotificationFeed {
  const NotificationFeed({required this.items, required this.unreadCount});

  final List<AppNotification> items;
  final int unreadCount;
}

abstract interface class NotificationSource {
  Future<NotificationFeed> load(AppRole role);

  /// Toàn văn theo ID; null khi không có hoặc không thuộc tài khoản (403/404).
  Future<AppNotification?> loadDetail(AppRole role, String id);

  Future<void> markRead(String id);
  Future<int> markAllRead();

  /// Nội dung tệp qua API có xác thực; chỉ giữ trong bộ nhớ.
  Future<Uint8List> loadAttachment(NotificationAttachment file);

  /// Tải tệp qua API có xác thực rồi lưu về máy.
  Future<void> saveAttachment(NotificationAttachment file);
}
