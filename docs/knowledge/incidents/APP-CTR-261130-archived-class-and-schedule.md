---
id: APP-CTR-261130-archived-class-and-schedule
type: contract
roles: [teacher]
screens: [class-roster, activity-schedule]
platforms: [both]
be_refs: [AUTH-03, EDU-117]
status: fixed
date: 2026-11-30
keywords: [năm học đã đóng, lịch hoạt động, danh sách lớp, 2201]
similar_to: []
---

# Giáo viên chưa xem được lớp và lịch năm đã đóng

Chọn năm 2025–2026 trên app debug. Tab Lớp học báo lỗi, mục Xem lại thiếu Lịch hoạt động.

## Attempts

| # | Cách thử | Kết quả |
| --- | --- | --- |
| 1 | Gọi danh sách trẻ và lịch của lớp đã dạy | HTTP 403 mã 2201 do các nguồn xét phân công hiện tại. |
| 2 | Đọc sổ điểm danh tại ngày cuối của phân công | HTTP 200, trả danh sách trẻ và cờ chỉ đọc. |

## Nguyên nhân và cách sửa

Tab Lớp học đọc sổ lịch sử theo `lastReadableDate` từ danh sách lớp của BE. Trang chủ mở Lịch hoạt động ở tuần của ngày đó. BE chỉ trả hoạt động đã ban hành thuộc những ngày giáo viên từng phụ trách.

## Kiểm thử hồi quy

`live_teacher_sources_test.dart` kiểm tra nguồn danh sách và tuần mở ban đầu. `ClassTeachingActivityServiceImplTest` kiểm tra lịch đã ban hành, ngày nằm ngoài phân công và lớp không có quyền.
