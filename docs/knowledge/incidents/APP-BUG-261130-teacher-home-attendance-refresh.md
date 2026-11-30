---
id: APP-BUG-261130-teacher-home-attendance-refresh
type: bug
roles: [teacher]
screens: [teacher-home, attendance]
platforms: [both]
be_refs: [ATT-01]
status: fixed
date: 2026-11-30
keywords: [điểm danh, trang chủ giáo viên, lưu, tải lại]
similar_to: []
---

# Trang chủ giáo viên giữ số điểm danh cũ sau khi lưu

Trên bản debug Android 16, mở Điểm danh từ Trang chủ, lưu rồi quay lại. Thẻ lớp và mục Cần làm giữ số cũ đến khi kéo làm mới.

## Attempts

| # | Cách thử | Kết quả |
| --- | --- | --- |
| 1 | Theo dõi dữ liệu Trang chủ và callback mở Điểm danh | Trang chủ đọc sổ khi khởi tạo hoặc kéo làm mới, việc quay lại giữ widget cũ. |
| 2 | Mô phỏng lưu qua API rồi quay về Trang chủ | Thẻ lớp và mục Cần làm đều đổi từ 0/1 sang 1/1 sau khi thêm lượt tải lại. |

## Nguyên nhân và cách sửa

Trang chủ tải lại sổ điểm danh khi quay về từ Điểm danh hoặc Trả trẻ có lối vào Điểm danh. Một yêu cầu đọc cũ đang chạy không ghi đè kết quả tải mới.

## Kiểm thử hồi quy

`test/features/teacher/teacher_home/teacher_home_screen_test.dart` thao tác trên màn Điểm danh và kiểm tra hai vị trí hiển thị số sau khi quay về.
