---
id: APP-CTR-261128-leave-preview-cutoff-code
type: contract
roles: [parent]
screens: [leave-notice]
platforms: [both]
be_refs: [ATT-05b, ATT-12]
status: fixed
date: 2026-11-28
keywords: [xin nghỉ, giờ chốt, 4017, 4021, 4032]
similar_to: []
---

# APP-CTR-261128-leave-preview-cutoff-code — Mã lỗi giờ chốt đổi

## Symptom

Ở form phụ huynh, chọn riêng hôm nay sau giờ chốt. Bản App cũ không tự chuyển sang xem trước Buổi chiều khi BE trả HTTP 409, mã `4017`.

## Điều kiện tái hiện

Ngày học đã qua giờ chốt và chưa đến giờ bắt đầu buổi chiều. Dùng tài khoản seed với BE local đã áp dụng V208.

## Attempts

| Cách thử | Kết quả |
| --- | --- |
| Đối chiếu bản App ở `ffcaf32` với `LeaveRequestServiceImpl.planLeave` | App cũ bắt `4021` để thử buổi chiều. BE mới trả `4017` cho đơn chỉ còn hôm nay và đã qua giờ chốt. |
| Gọi preview qua BE local với giờ nghiệp vụ giả lập | Riêng hôm nay trả `4017` cho Cả ngày. Buổi chiều trước giờ chiều trả `noticeOnly`. Khoảng còn ngày học phía sau trả cả `appliedDates` và `skippedDates`. |

## Root cause

BE dành `4021` cho khoảng không có ngày học. Trường hợp qua giờ chốt dùng `4017`, còn trường hợp tới giờ chiều dùng `4032`.

## Fix

Form thử preview Buổi chiều khi gặp `4017` trên khoảng chỉ gồm hôm nay. Kết quả preview quyết định khóa buổi. Giờ từ `GET /parent/attendance-schedule` dùng để hiển thị.

## Regression test

`test/features/parent/leave_notice/leave_notice_list_screen_test.dart` kiểm mã giờ chốt, khoảng không có ngày học, hết giờ chiều và khoảng còn ngày học kế tiếp.

## Ảnh hưởng

Phụ huynh chọn hôm nay hoặc khoảng bắt đầu từ hôm nay. App đọc lỗi và kết quả từ contract hiện tại.

## Lesson

Khi BE tách mã lỗi, rà các đoạn điều khiển trạng thái giao diện theo mã và cập nhật ca kiểm thử cho từng lỗi.
