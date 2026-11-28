---
id: APP-CTR-261128-teacher-menu-dish-names
type: contract
roles: [teacher]
screens: [teacher-menu]
platforms: [both]
be_refs: [NUT-08]
status: fixed
date: 2026-11-28
keywords: [thực đơn, dishes, allergens]
similar_to: []
---

# Thực đơn giáo viên hiển thị dữ liệu thô của món

## Điều kiện tái hiện

Mở thực đơn đã công bố trên bản debug Android 16 sau khi cập nhật backend local lên `73581b8b`. Tên món hiện kèm các trường kỹ thuật như `allergens` và mã chất gây dị ứng.

## Attempts

| # | Cách thử | Kết quả |
| --- | --- | --- |
| 1 | Đối chiếu `ClassMenuResponse.ClassMenuDish` | Mỗi món là đối tượng có `name` và `allergens`. |
| 2 | Dùng đối tượng món trong test tích hợp nguồn dữ liệu | Test tái hiện việc app hiển thị toàn bộ đối tượng. |

## Nguyên nhân và cách sửa

`LiveTeacherMenuSource` ghép các giá trị `dishes[].name` theo từng bữa. Bộ kiểm thử dùng phản hồi theo cấu trúc của backend và kiểm tra chuỗi tên món.
