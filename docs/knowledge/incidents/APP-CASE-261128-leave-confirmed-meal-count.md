---
id: APP-CASE-261128-leave-confirmed-meal-count
type: edge-case
roles: [parent]
screens: [leave-notice]
platforms: [both]
be_refs: [ATT-07, ATT-12, NUT-02]
status: fixed
date: 2026-11-28
keywords: [đơn nghỉ, huỷ đơn, sổ báo ăn, 6005]
similar_to: []
---

# APP-CASE-261128-leave-confirmed-meal-count — Sổ suất đã xác nhận chặn đơn nghỉ

## Symptom

Khi gửi hoặc hủy đơn tác động tới một ngày có sổ suất đã xác nhận, BE trả HTTP 409, mã `6005` và câu "Sổ báo ăn bữa này đã được xác nhận".

## Điều kiện tái hiện

Chọn ngày có sổ suất đã xác nhận trong DB kiểm thử. Thực hiện ca H3 của kịch bản thử tay với và khi bỏ bước mở lại sổ báo ăn.

## Attempts

| Nguồn kiểm tra | Kết quả |
| --- | --- |
| Kịch bản H3 và `LeaveRequestServiceImpl.ensureMealsOpen` | BE kiểm sổ khi tạo hoặc hủy đơn có thay đổi điểm danh, suất ăn. Preview thành công vẫn có thể gặp `6005` lúc ghi. |

## Root cause

BE kiểm tra trạng thái xác nhận lúc ghi và dùng lỗi này để bảo vệ số suất đã chốt.

## Fix

App giữ nguyên câu BE khi gửi hoặc hủy thất bại. Hộp xác nhận hủy hiển thị theo trạng thái thực tế trả về sau khi ghi.

## Regression test

Kịch bản H3 kiểm gửi và hủy khi sổ đã xác nhận và sau khi mở lại sổ trong môi trường thử.

## Ảnh hưởng

Áp dụng cho đơn tác động tới điểm danh và suất. Báo nghỉ chiều chỉ thông báo do BE xử lý theo ATT-05b.

## Lesson

Preview cung cấp thông tin cho form. Kết quả tạo hoặc hủy đơn xác nhận giao dịch đã ghi.
