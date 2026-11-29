---
id: APP-BUG-261130-pwa-login-redirect
type: bug
roles: [all]
screens: [login]
platforms: [ios, web]
be_refs: []
status: fixed
date: 2026-11-30
keywords: [PWA, login, Keycloak, gateway]
similar_to: []
---

# APP-BUG-261130-pwa-login-redirect

- Status: fixed local; chưa kiểm chứng iPhone/BE thật.
- Môi trường báo lỗi: iPhone Safari/PWA, APP dev sau PR #21; phiên bản iOS chưa rõ.
- Triệu chứng: người dùng bấm đăng nhập bị chuyển sang Keycloak, dù yêu cầu nhập trên form App.
- Root cause: `app.dart` chỉ truyền callback form khi `kIsWeb == false`; `MobileSession.signInWithPassword` chặn web và `restore` bỏ qua refresh token gateway trên web.
- Fix: dùng form gateway cho cả PWA; khôi phục refresh token gateway, giữ xử lý callback/phiên PKCE cũ.
- Regression: `mobile_session_gateway_test.dart` dùng `useWebAuth: true`, mô phỏng login, mở lại, refresh và logout; `mobile_session_web_test.dart` giữ các tình huống callback PKCE cũ.
- Kiểm thử: test gateway trước sửa thất bại với `PWA dùng đăng nhập PKCE`; sau sửa các test gateway, callback cũ, form đạt; toàn bộ `flutter test --no-pub` đạt 690 test, analyzer sạch, web debug build đạt. PWA dev gọi `/api/mobile/auth/login` bằng dữ liệu giả hợp lệ trả 503/1013; cần kiểm tra cấu hình gateway/Keycloak dev, chưa khẳng định nguyên nhân cụ thể từ mã lỗi.
- Verify: `node scripts/verify.mjs` → format ok, design FAIL do hai cảnh báo baseline ở `child_activities_screen.dart` ngoài phạm vi; `node scripts/check-ai-layer.mjs` → 0 lỗi, 8 cảnh báo khác.
- Giới hạn: refresh token PWA được lưu bởi `flutter_secure_storage` trên web; cần review bảo mật lưu trữ trình duyệt và kiểm chứng iOS Safari/PWA thật trước phát hành.
