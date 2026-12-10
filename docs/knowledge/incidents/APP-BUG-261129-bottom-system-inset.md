---
id: APP-BUG-261129-bottom-system-inset
type: bug
roles: [all]
screens: [evaluation]
platforms: [android]
be_refs: []
status: fixed
date: 2026-11-29
keywords: [cuộn, tràn đáy, system inset, SafeArea]
similar_to: []
---

# APP-BUG-261129-bottom-system-inset — Nội dung cuối trang bị thanh điều hướng che

## Triệu chứng

Ảnh báo lỗi Android cho thấy phần cuối của màn Đánh giá nằm dưới thanh điều hướng hệ thống.

## Tái hiện và nguyên nhân

Widget test đặt vùng hệ thống ở đáy là 48 px trên màn hình 360 × 800. Trước khi sửa, `Navigator` kết thúc ở y=800 thay vì y=752. `ListView` ở màn Đánh giá đã cuộn dọc và dùng lề riêng, nên mép cuối nội dung vẫn có thể nằm trong vùng hệ thống khi thiếu phần chừa đáy.

## Sửa và kiểm thử

Khung chung trong `lib/app.dart` dùng `SafeArea` cho cạnh đáy. Sau khi sửa, `test/app_layout_test.dart` xác nhận mép dưới dừng ở y=752 khi thanh điều hướng hiện và phần chừa đáy được bỏ khi bàn phím mở. `test/features/parent/evaluation/evaluation_screen_test.dart` xác nhận có thể cuộn đến lời cô nhắn sau khi mở nhóm mục tiêu với chữ ở tỉ lệ 2.0.
