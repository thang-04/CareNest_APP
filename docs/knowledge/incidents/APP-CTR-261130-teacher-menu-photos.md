---
id: APP-CTR-261130-teacher-menu-photos
type: contract
roles: [teacher]
screens: [teacher-menu]
platforms: [both]
be_refs: [NUT-36]
status: fixed
date: 2026-11-30
keywords: [thực đơn, ảnh bữa ăn, giáo viên]
similar_to: [APP-CTR-261128-teacher-menu-dish-names]
---

# Ảnh bữa ăn thiếu trong thực đơn giáo viên

Màn thực đơn giáo viên hiện “Chưa có ảnh bữa ăn” dù bếp đã đăng ảnh cùng ngày và cơ sở.

App đã đọc `meals[].photos` và gọi `GET /classes/{classId}/meal-photos/{photoId}/content`. BE thiếu danh sách ảnh trong phản hồi thực đơn và thiếu endpoint tải ảnh theo lớp.

BE trả ảnh theo cơ sở, ngày và bữa của thực đơn đã công bố. Endpoint tải ảnh kiểm tra phân công giáo viên và chỉ phục vụ ảnh hiện trong thực đơn lớp.
