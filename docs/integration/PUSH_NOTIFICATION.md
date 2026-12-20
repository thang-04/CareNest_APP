# Push Notification — Mobile

> **Cập nhật 2026-11-16:** Tiền duyệt Firebase Cloud Messaging cho spec 902. BE có `PUT/DELETE /me/devices`, `GET /me/notifications/{id}`, `GET /me/announcements/{id}` và API tải tệp có bearer. Xem [hướng dẫn cấu hình](FIREBASE_SETUP.md).
>
> **Cập nhật 2026-12-18:** Đã nhận push trên máy Android 16 thật (Xiaomi) qua BE local: App chạy nền, đã vuốt tắt và khóa màn hình. Application ID `vn.edu.carenest.app`; channel `carenest_updates` mức HIGH tạo ở `MainActivity` để hiện banner nổi. Đang mở App: đã đăng nhập hiện SnackBar; chưa đăng nhập hiện thanh thông báo hệ thống (`MainActivity` kênh `carenest/push`, từ 2026-12-20), chạm vào thì đăng nhập xong mở đúng thông báo. Chưa thử: môi trường dev trên VPS, iOS.
>
> **Cập nhật 2026-12-20:** Bản PWA nhận push (mục PWA bên dưới). Đã thử thật bằng Chrome trên máy tính với BE local; chưa thử trên điện thoại và trên dev.

## PWA
- `web/firebase-messaging-sw.js` nhận tin khi App đóng hoặc chạy nền. Cấu hình Firebase nằm ở hai nơi vì service worker không đọc được `--dart-define`: file này và `web_push_config.dart`; `push_access_test.dart` giữ hai bên trùng nhau. Đổi phiên bản `firebase_core` thì đổi phiên bản Firebase JS trong service worker theo.
- Trình duyệt chỉ mở hộp xin quyền khi người dùng vừa bấm. Sau đăng nhập App chỉ mời; nút "Bật thông báo" có ở lời mời và ở thẻ đầu tab Thông báo (`PushCoordinator.optIn`, `push_opt_in.dart`).
- Đăng ký `PUT /me/devices` với `platform: WEB` (BE V291). BE chưa có V291 thì trả lỗi và App hiện "Chưa bật được thông báo".
- iPhone, iPad: chỉ nhận được từ iOS 16.4 và khi mở từ biểu tượng ở Màn hình chính; mở trong tab Safari thì App hướng dẫn cách thêm.
- Chạm thông báo: App còn mở thì service worker báo ID sang cửa sổ đó; App đã đóng thì mở `/?notification=<id>`, đăng nhập xong mới vào chi tiết.
- Firebase chỉ giao tin cho trang khi cửa sổ đang hiện; cửa sổ bị che hoặc thu nhỏ thì hiện thông báo hệ thống.

## Nguyên tắc (dùng được)
- BE quyết định **khi nào** gửi (domain event after-commit → module `notification`, `BE:docs/modules/notification.md`). APP nhận, hiển thị, đăng ký token.
- **Không dữ liệu nhạy cảm trong push**: không tên trẻ kèm dữ liệu sức khỏe/dị ứng/quan sát, không số đo, không nội dung đánh giá. Nội dung chung: "Có cập nhật mới về con", "Số suất hôm nay đã được xác nhận".
- Payload chỉ gồm loại sự kiện + ID cần cho deep link. APP mở màn hình rồi **tải dữ liệu qua API có auth**; BE kiểm tra scope.
- Deep link: kiểm tra đăng nhập + role trước khi mở; ID ngoài scope ⇒ 403/404 ⇒ màn hình lỗi, không crash (`.claude/rules/navigation.md`, `docs/architecture/NAVIGATION.md` mục Deep link).
- Không chat, không nhắn tin 2 chiều (CareNest không thay Zalo).
- Gửi thất bại không ảnh hưởng nghiệp vụ (BE); APP không dựa vào push để đồng bộ dữ liệu — luôn refetch khi mở màn hình.
- Logout ⇒ hủy đăng ký device token (khi BE có endpoint).

## Điền khi chốt
- [ ] Provider + SDK; cấu hình Android/iOS (quyền thông báo, channel)
- [ ] Endpoint đăng ký/hủy device token; gắn token với user/phiên
- [ ] Danh mục loại sự kiện → role nhận → màn hình đích (thống nhất với BE)
- [ ] Hành vi foreground / background / app đã đóng
- [ ] Danh sách thông báo in-app (có lưu ở BE không)
