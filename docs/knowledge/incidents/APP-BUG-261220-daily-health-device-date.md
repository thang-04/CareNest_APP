---
id: APP-BUG-261220-daily-health-device-date
type: bug
roles: [teacher]
screens: [attendance, daily-health]
platforms: [both]
be_refs: [HLT-07, HLT-14, BE:docs/modules/attendance.md]
status: fixed
date: 2026-12-20
keywords: [điểm danh, sức khỏe trong ngày, hôm nay, giờ trường, đồng hồ DEV, DayInfoResponse.today]
similar_to: []
---

# APP-BUG-261220-daily-health-device-date — Sau điểm danh không nhập được sức khỏe

## Symptom
Giáo viên bấm "Lưu và sang Sức khỏe đầu ngày", chạm từng trẻ nhưng chỉ thấy lịch sử, không có ô nhập.

```text
Đang xem lịch sử, không sửa được
```

## Điều kiện tái hiện
Ngày của thiết bị khác ngày theo giờ trường: đồng hồ DEV đang giả lập ngày khác, hoặc thiết bị sai ngày.

## Attempts — đã thử
| # | Cách thử | Kết quả | Vì sao không đúng / bài học |
| --- | --- | --- | --- |
| 1 | Mở `DailyHealthScreen` với `initialDate` khác ngày máy, không truyền `today` | Tái hiện đúng lỗi | Route không truyền `today` nên màn dùng ngày máy |

## Root cause
Lỗi APP. `DailyHealthScreen` lấy hôm nay từ `DateTime.now()`, còn màn Điểm danh chuyển sang ngày BE trả (`day.date`). Hai ngày lệch nhau làm màn coi hôm nay là ngày cũ và mở form ở chế độ chỉ xem.

## Fix
`DailyHealthSheet.today` đọc `day.today` của BE. Màn sức khỏe dùng giá trị này để xác định hôm nay, giống màn Điểm danh. Lần tải đầu gửi nguyên ngày được chuyển sang.

## Regression test
`mở từ Điểm danh khi ngày của BE khác ngày máy ⇒ vẫn nhập được từng trẻ` tại `test/features/teacher/daily_health/daily_health_screen_test.dart`; `loadSheet_onlyPresentKidsWithLatest` kiểm tra `today`.

## Ảnh hưởng
Lối mở sức khỏe từ Điểm danh và Trả trẻ. Không đổi BE.

## Lesson
Màn có thao tác theo ngày phải lấy hôm nay từ response BE, không so với ngày máy.
