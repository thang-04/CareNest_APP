---
id: APP-BUG-261130-early-pickup-meal-visibility
type: bug
roles: [teacher]
screens: [attendance-batch]
platforms: [android]
be_refs: [ATT-02a, PCK-04, BE:docs/modules/attendance.md]
status: fixed
date: 2026-11-30
keywords: [trả sớm, điểm danh, bữa xế, suất ăn]
similar_to: [APP-BUG-261130-meal-choices-not-saved]
---

# App ẩn bữa xế đã lưu sau khi trẻ được trả sớm

## Điều kiện tái hiện

Giáo viên đã lưu đủ bữa cho trẻ và ghi nhận trả sớm. Mở màn **Trẻ tham gia ăn** trước giờ chốt bằng Dev Mode. App chỉ hiện Sáng và Trưa trong khi Web hiện đủ ba bữa.

## Attempts

| Kiểm tra | Kết quả |
| --- | --- |
| Đọc sổ lớp trên BE local | Bản ghi có `absentPart: AFTERNOON`, không có đơn nghỉ, `record.meals` bật đủ ba bữa. |
| Đối chiếu chức năng chọn bữa trên Web | Trước giờ chốt, Web dùng các bữa của lớp và đơn nghỉ nửa ngày còn hiệu lực. |

## Nguyên nhân và sửa

`KidAttendance.mealSessionsFor` dùng `record.absentPart` để lọc cả màn chọn bữa trước giờ chốt. PCK-04 cho phép trả sớm ghi nửa ngày chuyên cần và giữ nguyên bữa ăn. App áp dụng đơn nghỉ nửa ngày còn hiệu lực khi chọn bữa trước giờ chốt. Luồng sửa bữa sau giờ chốt vẫn dùng bản ghi như API yêu cầu.

## Kiểm thử hồi quy

`attendance_screen_test.dart` xác minh bản ghi trẻ về sớm vẫn hiện bữa xế đã tích và lưu được khi giáo viên tắt riêng bữa xế.
