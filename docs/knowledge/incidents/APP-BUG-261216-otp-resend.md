---
id: APP-BUG-261216-otp-resend
type: bug
roles: [all]
screens: [otp-verify]
platforms: [both]
be_refs: [AUTH-21]
status: fixed
date: 2026-12-16
keywords: [OTP, resend, 1007, ListView]
similar_to: []
---
# Mã OTP biến mất sau khi gửi lại bị từ chối

## Symptom
Widget test Flutter 3.47.7 trên Windows, API giả trả 429/1007. Ô OTP bị xóa dù người dùng chưa nhận mã mới.

## Điều kiện tái hiện
Nhập đủ mã, bấm gửi lại khi đồng hồ phía App đã hết nhưng BE vẫn giới hạn gửi.

## Attempts
1. Giữ nguyên đối tượng yêu cầu khi BE trả lỗi. Test vẫn đọc được chuỗi rỗng vì ô nhập bị tạo lại.
2. Dành sẵn một vị trí cho thông báo trong danh sách. Test giữ được mã cũ khi có lỗi và xóa mã khi gửi lại thành công.

## Root cause
Trong otp_verify_screen.dart, hai phần tử mới xuất hiện trước AppOtpField khi có lỗi. ListView bỏ state của ô cũ, trong khi biến mã bên ngoài vẫn giữ giá trị.

## Fix
Giữ nguyên chỉ mục ô nhập. Chỉ tạo lại màn OTP khi có phản hồi gửi mã thành công.

## Regression test
test/routing/password_recovery_test.dart kiểm tra 429, giá trị ô nhập, gửi lại thành công và xác minh.

## Ảnh hưởng
Các vai trò dùng chung màn OTP. Không thay đổi API.

## Lesson
Giữ ổn định vị trí các ô có controller nội bộ khi thêm thông báo lỗi vào ListView.
