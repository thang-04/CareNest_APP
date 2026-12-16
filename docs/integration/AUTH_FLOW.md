# Auth Flow — Mobile

> **Cập nhật 2026-11-29:** form App gọi gateway Mobile mới theo `BE:docs/contracts/AUTH_CONTRACT.md` và ADR-0027. Bản PKCE cũ vẫn được khôi phục trong giai đoạn chuyển. Chưa chạy trên Android thật hoặc BE/Keycloak thật.

## Đã biết (dùng được)
- Quyền = Role × Permission ∩ Access scope, kiểm tra ở BE (`BE:docs/business/USER_ROLES.md`, AUTH-07). APP chỉ ẩn/hiện UI theo dữ liệu BE.
- 401 / 403 trả envelope `{code, errorCode, desc, data}` như mọi lỗi khác (`BACKEND_INTEGRATION.md`).
- Refresh token gateway trong OS secure storage (khóa `auth.gateway.refresh`); phiên PKCE cũ dùng `auth.refresh`. Access token ở bộ nhớ. Đăng xuất xóa phiên cục bộ và cố gắng hủy đăng ký thiết bị bằng phiên cũ; ngoại tuyến không khẳng định server đã hủy.

## Luồng
1. **Cấu hình:** `--dart-define-from-file=env/local.json` với `CARENEST_API_BASE_URL` (`MobileConfig`); giữ `CARENEST_OIDC_ISSUER` để khôi phục phiên PKCE cũ. BE cần bật `CARENEST_MOBILE_AUTH_ENABLED=true` và bootstrap client confidential riêng trước khi phát hành App mới. Bản debug thiếu API URL ⇒ Đăng nhập giả + Xem thử.
2. **Đăng nhập:** `LiveLoginScreen` nhận SĐT/mật khẩu trong App; `MobileSession.signInWithPassword` gọi `POST /mobile/auth/login` qua HTTPS, sau đó `GET /accounts/me`. Mật khẩu tạm ⇒ 428 và form đặt mật khẩu mới trong App; xong đăng nhập lại bằng mật khẩu mới. App không có client secret Keycloak.
3. **Chọn chế độ** (`LiveModeController`, ADR-0022): `TEACHER` → `KITCHEN_STAFF` → `PARENT` (phụ huynh cần `childIds` không rỗng); chế độ cuối lưu theo `userId` (`LastModeStore`); chuyển bằng nút ở Trang chủ (G94-385). Không có chế độ nào (BGH, Admin — AUTH-21) ⇒ `/live/unsupported` "dùng trên Web".
4. **Ảnh chân dung:** App **không buộc** cập nhật khi đăng nhập (user chốt 13/11); `profileUpdateRequired` của `/accounts/me` không chặn phiên. Ảnh phụ huynh lấy ở hồ sơ tiếp nhận (PCK-02).
5. **Kích hoạt tài khoản** (AUTH-18, ADR-0026): link trên màn Đăng nhập ⇒ `/activate`; `POST /parent-activation` (công khai, `MobileApi.publicJson`) trả `username` ⇒ về form App đã điền SĐT. 400/1006 ⇒ "Mã kích hoạt sai hoặc đã hết hạn. Liên hệ nhà trường để gửi lại mã."
6. **Làm mới token:** token còn < 30 giây ⇒ refresh trước khi gửi; 401 ⇒ refresh 1 lần rồi gửi lại 1 lần (`MobileApi`). Phiên gateway gọi `POST /mobile/auth/refresh` và thay refresh token xoay vòng; 401 ⇒ xóa phiên, `expired = true`; lỗi mạng giữ phiên. Phiên PKCE cũ vẫn refresh qua Keycloak.
7. **Mở lại App:** `restore()` dùng refresh token trong secure storage; hỏng ⇒ coi như chưa đăng nhập.
8. **Đăng xuất:** hủy đăng ký thiết bị push, phiên gateway gọi `POST /mobile/auth/logout`; phiên PKCE cũ gọi Keycloak logout. Lỗi mạng vẫn xóa phiên trên máy và con đang chọn.
9. **Quên mật khẩu:** form đăng nhập Mobile mở `/forgot-password` trong App. Ba bước dùng chung một route, không đưa thông tin tài khoản hoặc mã vào lịch sử điều hướng. Thoát giữa chừng sẽ hủy trạng thái cục bộ. Khi đặt mật khẩu thành công, App trở về đăng nhập và xóa mật khẩu cũ trong form.

## Còn chờ
- [ ] Triển khai bốn API Mobile từ worktree BE riêng trước khi phát hành App. Xác minh gửi SMS/email, đổi mật khẩu, hủy phiên thật và Safari/PWA bằng tài khoản thử.
- [ ] Hồ sơ cá nhân, Đổi mật khẩu ở chế độ thật: hiện "Sắp có".
- [ ] Chạy trên Android thật theo checklist Task R7 của plan.

## Khôi phục mật khẩu Mobile — hợp đồng ngày 16/12/2026

Nguồn là AUTH_CONTRACT.md và OpenAPI của CareNest_BE-mobile-recovery. Dùng POST qua MobileApi.publicJson dưới `/mobile/auth/password`. Phụ huynh nhập SĐT đăng nhập, nhân sự nhập email. Tài khoản kiêm nhiệm dùng kênh của vai trò chính. Luôn có hướng dẫn liên hệ trường nếu không có email hoặc không nhận được mã.

| Bước | JSON gửi | data khi thành công |
| --- | --- | --- |
| /forgot | identifier | requestId, expiresAt, resendAvailableAt, expiresInSeconds, resendInSeconds |
| /resend | requestId | Như /forgot, dùng thời hạn mới |
| /verify | requestId, otp | resetToken, expiresAt |
| /reset | token lấy từ resetToken, newPassword, confirmPassword | null, trở về đăng nhập |

Không coi HTTP 200 ở bước yêu cầu là bằng chứng mã đã tới. Mã 1006 cho nhập lại, 1007 chờ gửi lại, 1008 bắt đầu lại, 1009 đổi mật khẩu khác, 1013 báo gián đoạn. Không tự gửi lại khi mất mạng. Chỉ giữ trạng thái trong bộ nhớ, xóa khi hủy hoặc hoàn thành. Không đưa định danh, mã hay token vào URL, log hoặc lưu trữ.

## Kiểm contract với Keycloak local
`CARENEST_SEED_PASSWORD=<mật khẩu seed> node scripts/check-auth-contract.mjs` (đổi đích bằng `CARENEST_OIDC_ISSUER`, `CARENEST_API_BASE_URL`).
