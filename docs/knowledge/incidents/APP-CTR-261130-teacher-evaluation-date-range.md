---
id: APP-CTR-261130-teacher-evaluation-date-range
type: contract
roles: [teacher]
screens: [kid-evaluation]
platforms: [both]
be_refs: [OBS-03]
status: fixed
date: 2026-11-30
keywords: [đánh giá trẻ, development, start, end, 9005]
similar_to: []
---

# Mở đánh giá từng trẻ báo lỗi tải

Chọn một trẻ trong Đánh giá trên bản debug Android 16 kết nối BE local.

## Attempts

| # | Cách thử | Kết quả |
| --- | --- | --- |
| 1 | Đọc log BE khi mở đánh giá | API hồ sơ phát triển trả HTTP 400, mã 9005. |
| 2 | Gọi lại với hai mốc ngày của năm đang học và ngày giả lập | HTTP 200, có lớp và các ngày đánh giá. |

## Nguyên nhân và cách sửa

App gọi `GET /assessment/children/{childId}/development` thiếu `start` và `end`. App dùng ngày của năm học BE trả và giới hạn ngày kết thúc đến hôm nay theo đồng hồ nghiệp vụ. Màn chi tiết hiện thông báo BE khi yêu cầu bị từ chối và thử tải lại phần bị lỗi.

## Kiểm thử hồi quy

`test/features/teacher/daily_review/live_daily_review_source_test.dart` kiểm tra khoảng ngày của năm đang học và năm đã đóng, cùng dữ liệu đánh giá trả về.
