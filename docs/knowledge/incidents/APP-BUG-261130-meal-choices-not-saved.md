---
id: APP-BUG-261130-meal-choices-not-saved
type: bug
roles: [teacher]
screens: [attendance-batch]
platforms: [android]
be_refs: [ATT-02a, ATT-07, BE:docs/modules/attendance.md]
status: fixed
date: 2026-11-30
keywords: [điểm danh, suất ăn, bữa xế, ăn đủ]
---

# Web vẫn hiện Ăn đủ sau khi bỏ bữa xế trên App

## Điều kiện tái hiện

Giáo viên dùng bản Android debug với BE local, vào `Điểm danh → Tham gia ăn` trước giờ chốt. Tắt bữa xế của một trẻ có mặt và bấm **Xong**. Web mở cùng lớp và ngày vẫn hiện Ăn đủ.

## Attempts

| Kiểm tra | Kết quả |
| --- | --- |
| Đối chiếu log app và sổ đã ghi | BE nhận các lần đọc sổ. Thao tác tại màn chọn bữa chưa phát sinh yêu cầu lưu nên sổ vẫn ghi đủ các bữa. |
| Đối chiếu hợp đồng `PUT /classes/{classId}/attendance` | BE nhận `AFTERNOON: false` cùng các bữa khác và đọc lại qua sổ điểm danh. |

## Nguyên nhân và sửa

App trả lựa chọn về nháp khi đóng màn chọn bữa. Nút **Lưu điểm danh và suất ăn** gọi luồng lưu điểm danh hiện có, tải lại số suất sau khi BE nhận. Web đọc lại sổ và số suất định kỳ khi tab đang mở hoặc khi quay lại tab, đồng thời giữ nháp của hàng đang sửa.

## Kiểm thử hồi quy

`test/features/teacher/attendance/attendance_screen_test.dart` kiểm trực tiếp lần bấm lưu tại màn chọn bữa. Trẻ vẫn ăn sáng và trưa, bữa xế được gửi là `false` và App giữ người dùng ở màn Điểm danh.
