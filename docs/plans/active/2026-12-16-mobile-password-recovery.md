---
title: Khôi phục mật khẩu ngay trong App
status: in-progress
owner: CareNest team
jira: TBD-4 / FE-FEAT-0
branch: feature/TBD-4-FE-FEAT-0-mobile-password-recovery
modules: [identity-access]
rules: [AUTH-18, AUTH-21]
risk: high
created: 2026-12-16
updated: 2026-12-16
---
# Khôi phục mật khẩu ngay trong App

## Context
App dev 97f1a00 tạo URL Keycloak ở lib/routing/app_router.dart:1033–1043 và mở trình duyệt ở lib/features/auth/presentation/screens/live_login_screen.dart:135–140. Ba màn tại lib/routing/app_router.dart:938–960 mới nối bản xem thử. docs/integration/AUTH_FLOW.md:21 đã cũ.

BE dev a2d64d5d, đường dẫn Java tính từ src/main/java/com/carenest. controller/account/MobileAuthController.java:23–69 chưa có khôi phục. controller/account/ParentRecoveryController.java:29 và config/SecurityConfig.java:108–110 yêu cầu khóa nội bộ. service/account/impl/ParentSmsRecoveryServiceImpl.java:36–44 lọc vai trò chính PARENT rồi đổi và gửi mật khẩu tạm. dto/account/AuthRequests.java:20 và service/account/impl/AuthServiceImpl.java:478 dùng email cho tài khoản Web.

## Quyết định đã chốt
Người dùng yêu cầu nối các màn trong App ngày 16/12. BE quản lý quyền, xác minh và đổi mật khẩu. Giữ đăng nhập, kích hoạt, đổi mật khẩu tạm và Web hiện có.

## Làm rõ nghiệp vụ
AUTH-18 và AUTH-21 (CONFIRMED, BE docs/business/BUSINESS_RULES.md:43,46) quy định tài khoản phụ huynh và vai trò App. OTP khôi phục riêng là đề xuất trong BE:docs/plans/active/2026-11-29-parent-self-service-sms-recovery.md:23–30 của checkout local. Cần cập nhật theo dev trước khi triển khai.

### Câu hỏi mở
- [x] Ngày 16/12 người dùng duyệt bổ sung API BE và sửa router dùng chung cho luồng OTP trong App.
- [x] Phụ huynh dùng SĐT, giáo viên và bếp dùng email khôi phục nếu có. Tài khoản kiêm nhiệm dùng một mật khẩu chung. Trường hợp thiếu kênh thì hướng dẫn liên hệ nhà trường.

## Acceptance criteria
- AC-1 (AUTH-21) Bấm Quên mật khẩu trên Android, iOS hoặc PWA mở form nội bộ. Quay lại không giữ mã hay mật khẩu.
- AC-2 (AUTH-18/21, đề xuất) BE xác định kênh và điều kiện. Phản hồi chung cho tài khoản có và không tồn tại. Chặn gửi lặp, gửi lại theo hạn BE, mã cũ mất hiệu lực. Không đổi mật khẩu khi mới yêu cầu mã.
- AC-3 (AUTH-21, đề xuất) Xác minh thành công mới đặt được mật khẩu. Bằng chứng dùng một lần, hết hạn theo BE. Thu hồi phiên cũ, xóa trạng thái và về đăng nhập. Không ghi thông tin khôi phục vào URL, log hay bộ nhớ bền.

## Key decisions
| Quyết định | Chọn | Phương án khác | Vì sao |
| --- | --- | --- | --- |
| Khôi phục | Đề xuất API OTP cho App | Dùng lại trang Keycloak | API cho phép hoàn thành trong App. Không nhúng khóa nội bộ hoặc chuyển OTP Web sang SMS. |
| Trạng thái | Giữ trong bộ nhớ của luồng | Truyền qua URL | Tránh lộ dữ liệu qua lịch sử PWA. |

## Phases
### Phase 1 — Chốt hợp đồng trước khi nối
BE cần duyệt riêng. Đề xuất các thao tác yêu cầu mã theo định danh, gửi lại theo mã yêu cầu, xác minh OTP để cấp bằng chứng ngắn hạn và đổi mật khẩu với bằng chứng đó. BE chốt đường dẫn, DTO, hạn gửi lại, trạng thái lỗi và giới hạn theo IP/tài khoản. Ví dụ nghiệp vụ với tài khoản giả, gửi mã chỉ trả mã yêu cầu và thời gian chờ, không trả OTP. BE kiểm tra kênh nhân sự và chính sách tài khoản kiêm nhiệm. Không mở API nội bộ. Đề nghị ghi khoảng trống này vào BE:docs/knowledge/CROSS_MODULE_ISSUES.md.

Điều kiện kết thúc gồm OpenAPI và test BE cho AC-2/3, cập nhật docs/integration/AUTH_FLOW.md, chạy node scripts/verify.mjs đạt VERIFY PASS full, skip 0. Dừng chờ review.

### Phase 2 — Nối App và kiểm thử
Trong lib/features/auth thêm nguồn dữ liệu qua MobileApi.publicJson (lib/core/integration/mobile_api.dart:38). Sửa presentation/screens/{live_login_screen,forgot_password_screen,otp_verify_screen,new_password_screen}.dart và lib/routing/app_router.dart. Thay mở trình duyệt bằng callback, chờ BE trước khi chuyển bước, xử lý lỗi mạng, hủy và gửi lại. Không tự thử lại thao tác ghi. Tách kiểm thử thành test/features/auth/password_recovery_test.dart và test/routing/password_recovery_test.dart.

Điều kiện kết thúc gồm AC-1–3, node scripts/verify.mjs đạt VERIFY PASS full, skip 0 và kiểm tra riêng thiết bị/PWA trên môi trường thử. Dừng chờ review.

## Test matrix
| AC | Rule | Test | Phase | Kết quả |
| --- | --- | --- | --- | --- |
| 1 | AUTH-21 | Router thật, quay lại, tải lại PWA, không mở trình duyệt | 2 | Pixel 9 và Chrome với API giả, chưa thử iOS hoặc PWA cài đặt |
| 2 | AUTH-18/21 | BE và widget với dữ liệu giả, gửi lại, mã sai/hết hạn, mất mạng, giới hạn gửi, 5xx | 1–2 | Kiểm tra riêng từng phía, chưa gửi SMS/email thật |
| 3 | AUTH-21 | BE và widget, từ chối bỏ bước, bằng chứng hết hạn/dùng lại, đăng nhập lại, phiên cũ bị từ chối | 1–2 | Đã kiểm tra tới màn đăng nhập, chưa xác minh phiên Keycloak thật |

## Rủi ro & rollback
Giữ luồng cũ đến khi kiểm chứng kênh gửi bằng tài khoản thử. Nếu lỗi, khôi phục callback cũ và tắt API mới tại BE. Không tác động luồng kích hoạt. Không gửi SMS thật trong kiểm thử tự động.

## Validation log
- [x] Đã kiểm tra hai SHA dev với GitHub và đối chiếu nguồn, phân biệt dự thảo với API thật.
- [x] AC có test và điều kiện kết thúc. Tách BE thành kế hoạch riêng, App tối đa 8 file mã và test.
- [x] impact.mjs báo router dùng chung, lib/app.dart dùng trực tiếp, 0 nhóm giao diện phát hiện tĩnh, chưa khai người phụ trách.

## Progress log
### 2026-12-16 — Chờ duyệt
Đã khảo sát. Chưa thay đổi code, chưa gửi SMS hay đổi mật khẩu.

### 2026-12-16 — Phase 1
Người dùng duyệt phương án App và BE. Tách worktree CareNest_BE-mobile-recovery tại a2d64d5d để bảo toàn checkout chính. Kế hoạch BE tại docs/plans/active/2026-12-16-mobile-password-recovery.md trong worktree đó.

### 2026-12-16 — Phase 1, chờ review
- Đã duyệt bốn POST và SecurityConfig. Hợp đồng và snapshot trong worktree BE riêng. Chưa commit hoặc triển khai. Đã cập nhật docs/integration/AUTH_FLOW.md.
- Test quyền truy cập trước sửa nhận 401, sau sửa bốn POST đi qua filter và các đường dẫn đối chứng vẫn bị chặn. PostgreSQL Testcontainers chạy với nhà cung cấp SMS, email và Keycloak giả lập. Lệnh Maven và kết quả chi tiết trong kế hoạch BE.
- App chạy node scripts/verify.mjs → VERIFY PASS full | format ok | design ok | analyze ok | tests 704 fail 0 skip 0 | 61s. Đây là kiểm tra hồi quy trước khi nối client.
- Khác kế hoạch ban đầu, dùng chung thời gian chờ khi quay lại màn đầu và gửi lại. Với 429/1007 giữ nguyên yêu cầu đang có. Mã 1021 cho nhập mật khẩu khác.
- Tiếp theo sau review là nối form thật, OTP và đặt mật khẩu. Chưa kiểm tra nhà cung cấp thật, cấu hình IP qua proxy, thiết bị hoặc Safari/PWA.

### 2026-12-16 — Phase 2, chờ review
- Người dùng duyệt Phase 2. Đã nối router thật với PasswordRecoveryFlow và PasswordRecoveryApi. Ba màn dùng chung một route, chỉ giữ mã trong bộ nhớ. Bản xem thử giữ hành vi cũ. Chưa commit.
- Cả bốn POST được kiểm tra bằng API giả trên Pixel 9 giả lập (APK debug, adb reverse) và Chrome 390 × 844 (bản web debug, Playwright). Đều quay lại form đăng nhập với thông báo thành công. Chrome cô lập mạng ngoài, không tải Firebase. Trình chạy flutter test --platform chrome kẹt khi tải suite nên đã dừng và thử bản web trực tiếp.
- Widget test tại test/routing/password_recovery_test.dart. Đã sửa lỗi mất mã khi bị giới hạn gửi lại, xem APP-BUG-261216-otp-resend. Android chạy trước chỉnh sửa giữ mã này, Chrome chạy sau.
- Chưa triển khai bốn API lên dev, chưa kiểm tra liên thông BE thật với App, SMS, email, Keycloak hay iOS. Không phát hành client trước BE.
- Verify sau lần sửa code cuối, node scripts/verify.mjs → VERIFY PASS full | format ok | design ok | analyze ok | tests 710 fail 0 skip 0 | 103s | log verify.log
