---
title: Form đăng nhập thật trên App CareNest
status: in-progress
owner: CareNest team
jira: chưa gán
branch: detached HEAD (CareNest_APP-video)
modules: [identity-access]
rules: [AUTH-18, AUTH-21, AUTH-28]
risk: high
created: 2026-11-29
updated: 2026-11-29
---
# Form đăng nhập thật trên App CareNest

Plan BE và hợp đồng nguồn: `BE:docs/plans/active/2026-11-29-mobile-owned-login.md`. Chỉ triển khai sau khi Phase 1 trả hợp đồng API đã kiểm chứng.

## Context

`lib/core/integration/mobile_session.dart:45` mở Keycloak bằng `authorizeAndExchangeCode`. `lib/features/auth/presentation/screens/live_login_screen.dart:49` chỉ có nút đăng nhập; `login_screen.dart:15` đã có form nhưng chưa nối phiên thật. Yêu cầu user 29/11: nhập trên UI App.

## Acceptance criteria

- AC-1: Form nhận SĐT/mật khẩu, báo lỗi ngay trong App, đăng nhập thành công vào đúng chế độ của tài khoản.
- AC-2: Mật khẩu tạm mở màn đặt mật khẩu mới trong App rồi đăng nhập; không có phiên trước khi hoàn tất.
- AC-3: Restore, refresh xoay vòng, logout và xóa dữ liệu người trước trên máy dùng chung.
- AC-4: Bản release không log mật khẩu/token, không chứa client secret, chỉ gọi HTTPS.

## Phases

### Phase 1 — Mobile client

- Files: M `lib/features/auth/presentation/screens/live_login_screen.dart`, `lib/core/integration/mobile_session.dart`, `lib/routing/app_router.dart`; C adapter cho Mobile auth API và test; cập nhật `mobile_config.dart` nếu cần cờ opt-in.
- Steps: test widget form và state session → nối contract BE → test role/first-login/refresh/logout → chạy thiết bị với BE thử nghiệm.
- Exit: `node scripts/verify.mjs` PASS và đăng nhập E2E phụ huynh, GV, bếp PASS.
- Dừng chờ user review.

## Validation log

- [x] Phần client tách khỏi plan BE.
- [x] BE controller/service test và OpenAPI snapshot đạt; Keycloak extension E2E 29/29 đạt trên stack cô lập.
- [ ] Gán mã Jira và branch làm việc trước commit.

## Progress log

### 2026-11-29 — Form App và phiên gateway đã nối, chờ thiết bị/BE E2E

- Commit: chưa commit.
- Verify: `dart format --output=none --set-exit-if-changed lib test` → 327 file, 0 đổi; `node scripts/check-design.mjs` → ok; `flutter analyze --no-pub` → no issues; `flutter test --no-pub` → 514 test PASS sau lần sửa code cuối.
- `flutter build apk --debug --no-pub --dart-define=CARENEST_API_BASE_URL=https://example.invalid/api` → build thành công `build/app/outputs/flutter-apk/app-debug.apk`; URL giả chỉ dùng để kiểm build, không phải bằng chứng đăng nhập BE.
- `node scripts/verify.mjs` bị kẹt ở bước gọi `dart` qua `cmd` trên Windows (log rỗng); đã dừng tiến trình và chạy thủ công từng bước tương đương bằng Flutter 3.47.6.
- Chưa kiểm: thao tác trên Android/emulator (ADB không có thiết bị/AVD), App gọi BE/Keycloak thật; không coi build APK hoặc widget test là runtime E2E.
