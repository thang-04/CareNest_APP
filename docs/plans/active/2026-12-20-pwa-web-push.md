---
title: Thông báo đẩy cho bản PWA
status: in-progress
owner: Giáp
jira: TBD-4 / FE-FEAT-0
branch: feature/TBD-4-FE-FEAT-0-app-foundation
modules: [notification]
rules: [PAR-11, PAR-12]
risk: high
created: 2026-12-20
updated: 2026-12-20
---
# Thông báo đẩy cho bản PWA

## Context
App đang triển khai bằng PWA tại `https://app-dev.carenest.edu.vn`, nhưng thông báo đẩy mới chạy trên Android:

- `lib/features/shared/notifications/data/push_coordinator.dart:43` gọi `Firebase.initializeApp()` không có `FirebaseOptions` ⇒ bản web luôn dừng ở `PushIssue.unavailable` và hiện "Chưa bật được thông báo đẩy trên bản này".
- `lib/core/integration/mobile_api.dart:142-148` gửi cứng `platform: 'ANDROID'`.
- `https://app-dev.carenest.edu.vn/firebase-messaging-sw.js` trả `index.html` (kiểm 20/12): chưa có service worker nhận tin.
- BE chỉ nhận `ANDROID`, `IOS`: enum `DevicePlatform` và ràng buộc `ck_device_tokens_platform` (`BE:src/main/resources/db/migration/V66__create_pickups_notifications_parent_photos.sql:83`).

## Quyết định đã chốt
1. App triển khai bằng PWA và cần nhận thông báo đẩy — user, 20/12/2026.
2. Dùng project Firebase `carenest-ce9f9`; user đã đăng ký app Web và tạo khóa VAPID — 20/12/2026.
3. User duyệt plan và giữ nguyên khóa Firebase đang dùng — 20/12/2026.

## Làm rõ nghiệp vụ
- **Hiểu nghiệp vụ:** phụ huynh, giáo viên, bếp dùng PWA nhận cùng các thông báo như bản Android. BE vẫn quyết định khi nào gửi, gửi cho ai và nội dung.
- **Ảnh hưởng:** APP (đăng nhập, tab Thông báo của 3 vai trò) · BE module `notification` (contract `PUT/DELETE /me/devices` nhận thêm `WEB`). Bản Android giữ nguyên hành vi. FE web quản trị không dùng `/me/devices`.

### Câu hỏi mở
- [x] Chỗ đặt nút bật thông báo: theo Key decisions.
- [x] Mã Jira phần BE: giả định theo user "dùng key cũ" là `G94-180`, nhánh `feature/G94-180-BE-FEAT-272-web-push`; xác nhận lại trước khi commit.

## Acceptance criteria
- **AC-1:** Given PWA chưa được hỏi quyền, When đăng nhập xong, Then App mời bật thông báo và chỉ mở hộp xin quyền sau khi người dùng bấm "Bật".
- **AC-2:** Given người dùng cho phép, Then App lấy token bằng khóa VAPID và đăng ký `PUT /me/devices` với `platform: WEB`.
- **AC-3:** Given PWA đang đóng hoặc chạy nền, When BE gửi tin, Then máy hiện thông báo; chạm vào thì mở đúng chi tiết thông báo (chưa đăng nhập thì đăng nhập xong mới mở).
- **AC-4:** Given iPhone mở trong tab Safari, Then App hướng dẫn "Thêm vào Màn hình chính", không báo lỗi.
- **AC-5:** Given quyền đã bị chặn, Then App chỉ cách mở lại trong cài đặt trình duyệt.
- **AC-6:** Given đăng xuất, Then gỡ đăng ký thiết bị `WEB`.
- **AC-7:** Bản Android không đổi: vẫn gửi `ANDROID`, vẫn xin quyền ngay sau đăng nhập.

## Key decisions
| Quyết định | Chọn | Phương án khác | Vì sao |
| --- | --- | --- | --- |
| Chỗ bật thông báo | Lời mời có nút "Bật" sau đăng nhập, và một thẻ ở đầu tab Thông báo khi chưa bật | Chỉ trong Tài khoản | iPhone bắt buộc xin quyền sau thao tác bấm; để trong Tài khoản thì ít người thấy |
| Mở đúng thông báo khi chạm | Service worker đọc `notificationId` có sẵn trong payload | BE gửi `webpush.fcm_options.link` | BE không phải biết địa chỉ PWA |
| Cấu hình Firebase web | Hằng số trong code App và service worker | `--dart-define` | Giá trị công khai; service worker không đọc được dart-define |
| Loại thiết bị | Thêm `WEB` ở BE | Gửi `ANDROID` từ web | Ghi sai dữ liệu, sau này không tách được thống kê và xử lý lỗi |

## Phases
### Phase 1 — BE nhận thiết bị `WEB`
- Files: M `DevicePlatform.java` · C migration sửa `ck_device_tokens_platform` (số lấy theo `dev` lúc làm, hiện lớn nhất V290) · M `docs/modules/notification.md`, `docs/database/DATA_DICTIONARY.md`, OpenAPI snapshot
- Tests: đăng ký và gỡ thiết bị `WEB`; giá trị lạ vẫn bị từ chối
- Exit: verify BE đạt. **Dừng chờ user review.**

### Phase 2 — App web nhận thông báo
- Files: C `web/firebase-messaging-sw.js` · C cấu hình Firebase web · M `push_coordinator.dart`, `mobile_api.dart`, `app.dart`, màn Thông báo · M `deploy/nginx.conf` (không cache service worker; thiếu file thì 404) · M `docs/integration/PUSH_NOTIFICATION.md`, `FIREBASE_SETUP.md`
- Tests: AC-1, AC-2, AC-4 → AC-7 bằng `PushProvider` giả; service worker bằng `node --test`
- Exit: `node scripts/verify.mjs` → `VERIFY PASS full`; `flutter build web --release` đạt; thử thật ở `localhost:3000` với BE local. **Dừng chờ user review.**

### Phase 3 — Dev và điện thoại thật
- BE lên dev trước App. PM nạp khóa `carenest-ce9f9` trên VPS dev.
- Thử: Chrome Android, và iPhone iOS ≥ 16.4 mở từ icon Màn hình chính; App đang mở, chạy nền, đã đóng.

## Rủi ro & rollback
| Rủi ro | Tác động | Giảm thiểu | Rollback |
| --- | --- | --- | --- |
| App lên dev trước BE | Đăng ký thiết bị lỗi 400 | Merge BE trước | Revert PR App |
| VPS còn khóa project cũ `carenest-2d638` | FCM báo `SENDER_ID_MISMATCH`, BE xóa thiết bị | PM nạp khóa mới trước khi thử | Trả `.env` dev về bản sao lưu |
| Safari iPhone chỉ hỗ trợ khi đã thêm vào Màn hình chính | Người dùng tưởng lỗi | AC-4 | — |
| Service worker bản cũ bị cache | Không nhận bản sửa | `Cache-Control: no-cache` | — |

## Validation log
- [x] Khẳng định về code có `file:line`
- [x] Đổi contract ⇒ consumer cụ thể: chỉ App gọi `/me/devices`
- [x] Mỗi phase có Exit
- [x] >8 file nhưng chia 3 phase, mỗi phase một repo hoặc một môi trường

## Progress log
- 2026-12-20 — Phase 1 xong trên nhánh BE `feature/G94-180-BE-FEAT-272-web-push` (V291, enum `WEB`, tài liệu, OpenAPI). Test: `PickupIntegrationTest`, `OpenApiSnapshotTest` và các test thông báo đạt; chưa chạy toàn bộ suite BE.
- 2026-12-20 — Phase 2 code xong. Đã thử thật: Chrome máy tính + BE local 8081 + Firebase `carenest-ce9f9` — mời sau đăng nhập, bật, đăng ký `WEB`, tin khi App mở / chạy nền / đã đóng, mở đúng chi tiết, đăng xuất gỡ thiết bị. Màn iPhone và màn bị chặn thử bằng trình duyệt giả lập. Lệnh chạm vào thông báo hệ thống chỉ kiểm bằng test service worker, chưa chạm tay.
- 2026-12-20 — User cho commit và đẩy cả hai nhánh.
- Tiếp: PR BE vào dev trước, rồi PR App → Phase 3 trên điện thoại thật.
