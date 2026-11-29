---
id: APP-CTR-261129-daily-health-temperature-required
type: contract
roles: [teacher]
screens: [daily-health]
platforms: [both]
be_refs: [HLT-07, HLT-14, BE:docs/modules/health.md]
status: fixed
date: 2026-11-29
keywords: [sức khỏe trong ngày, thân nhiệt, temperature, HTTP 400]
similar_to: []
---

# APP-CTR-261129-daily-health-temperature-required — APP cho bỏ trống thân nhiệt

## Symptom
Màn ghi sức khỏe ghi “không bắt buộc” và gửi `temperature: null`, trong khi BE từ chối request thiếu thân nhiệt.

```text
HTTP 400: Vui lòng nhập thân nhiệt
```

## Điều kiện tái hiện
Giáo viên mở Sức khỏe trong ngày, chọn một trẻ có mặt, để trống thân nhiệt rồi bấm Lưu trên bản debug Android hoặc iOS.

## Attempts — đã thử
| # | Cách thử | Kết quả | Vì sao không đúng / bài học |
| --- | --- | --- | --- |
| 1 | Đối chiếu form APP với `DailyHealthRequest` của BE và validation Web | APP coi thân nhiệt là tùy chọn; BE và Web đều bắt buộc | Client phải bám DTO BE hiện hành |

## Root cause
APP giữ quy tắc cũ tại `daily_health_entry_screen.dart`: chỉ kiểm tra khoảng giá trị khi ô có nội dung. Test HLT-14 cũng khẳng định sai rằng lần ghi có thể có `temperature == null`. BE dùng `@NotNull` cho `DailyHealthRequest.temperature`.

## Fix
Bỏ nhãn “không bắt buộc”, chặn lưu khi rỗng và hiển thị “Vui lòng nhập thân nhiệt.”. Đồng thời bổ sung `escortPhone` của thông tin chuyển viện để request/response APP khớp DTO BE và Web.

## Regression test
`Bỏ trống thân nhiệt ⇒ báo bắt buộc, không gửi` tại `test/features/teacher/daily_health/daily_health_screen_test.dart`; kiểm thử nguồn live xác nhận `escortPhone` được gửi và đọc lại.

## Ảnh hưởng
Chỉ màn Sức khỏe trong ngày của giáo viên. Không đổi BE, không lưu dữ liệu sức khỏe trên thiết bị và không ảnh hưởng điểm danh–suất ăn.

## Lesson
Khi một domain model dùng chung cho request và response có field nullable để đọc dữ liệu cũ, validation form vẫn phải theo ràng buộc bắt buộc của request BE.
