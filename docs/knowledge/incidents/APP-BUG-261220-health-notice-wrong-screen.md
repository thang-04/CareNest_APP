---
id: APP-BUG-261220-health-notice-wrong-screen
type: bug
roles: [parent]
screens: [notifications, parent-health]
platforms: [both]
be_refs: [HLT-14, PAR-07]
status: fixed
date: 2026-12-20
keywords: [thông báo, sức khỏe trong ngày, DAILY_HEALTH_NOTED, ngày ghi nhận, đồng hồ DEV]
similar_to: [APP-BUG-261220-daily-health-device-date]
---

# APP-BUG-261220-health-notice-wrong-screen — Thông báo sức khỏe mở sai màn, sai ngày

## Symptom
Giáo viên đã lưu sức khỏe ngày 30/12. Phụ huynh mở thông báo, bấm nút thì tới "Điểm danh & bữa ăn" của ngày 20/12:

```text
Chủ Nhật, 20/12/2026: chưa có dữ liệu điểm danh.
```

## Điều kiện tái hiện
Mở thông báo `DAILY_HEALTH_NOTED` vào ngày khác ngày ghi nhận: xem lại thông báo cũ, hoặc tab phụ huynh không giả lập cùng ngày với tab giáo viên (đồng hồ DEV riêng từng tab).

## Root cause
Lỗi APP. `parentNotificationTarget` đưa `DAILY_HEALTH_NOTED` về màn điểm danh và không truyền ngày, dù nội dung BE ghi "Mở Sổ sức khỏe để xem chi tiết".

## Fix
Nút "Xem sức khỏe" mở Sức khỏe, tab Hằng ngày, đúng ngày ghi nhận. Ngày lấy từ `dd/MM/yyyy` trong nội dung vì BE chưa gửi trường ngày; thiếu thì dùng ngày gửi. Không lấy thẳng ngày gửi: giáo viên có thể nhập bù cho ngày được mở lại. Ngày ghi nhận sau ngày máy vẫn xem được.

## Regression test
`test/routing/notification_targets_test.dart`, `test/routing/live_ui_router_test.dart` (live_dailyHealthNotification_opensRecordedDay), `test/features/parent/health_book/health_book_screen_test.dart`.

## Lesson
Thông báo gắn với một ngày phải mang ngày đó tới màn đích. Đề xuất BE gửi `link` có `date=` như thông báo thực đơn.
