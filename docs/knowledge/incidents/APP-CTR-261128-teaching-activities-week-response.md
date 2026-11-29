---
id: APP-CTR-261128-teaching-activities-week-response
type: contract
roles: [teacher]
screens: [teacher-home, activity-schedule]
platforms: [both]
be_refs: [OBS-07, EDU-01]
status: fixed
date: 2026-11-28
keywords: [lịch hoạt động, trang chủ giáo viên, teaching-activities, days]
similar_to: []
---

# Trang chủ giáo viên không tải khi backend trả lịch hoạt động

## Điều kiện tái hiện

Mở Trang chủ hoặc Lịch hoạt động trên bản debug Android 16 sau khi backend local cập nhật lên `73581b8b`.

## Attempts

| # | Cách thử | Kết quả |
| --- | --- | --- |
| 1 | Gọi các API của Trang chủ bằng tài khoản giáo viên dev | HTTP 200. Lịch hoạt động trả đối tượng tuần với `classId`, `weekStart`, `published` và `days`. |
| 2 | Dùng cấu trúc phản hồi thật trong test của Trang chủ và Lịch hoạt động | Cả hai test tái hiện lỗi ép kiểu `Map` thành `List`. |

## Nguyên nhân và cách sửa

`LiveActivityScheduleSource` đọc phản hồi theo tuần và lấy hoạt động từ `days`. Ngày có danh sách hoạt động rỗng hiển thị trạng thái chưa có lịch. Trang chủ lấy hoạt động hôm nay từ cùng nguồn.

## Kiểm thử hồi quy

`test/features/teacher/live/live_teacher_sources_test.dart` kiểm tra Trang chủ nhận hoạt động hôm nay, Lịch hoạt động đọc đúng ngày và ngày trống mở trạng thái chưa có lịch.
