---
id: APP-BUG-261130-unread-notification-count
type: bug
roles: [parent]
screens: [parent-home, notifications]
platforms: [both]
be_refs: []
status: fixed
date: 2026-11-30
keywords: [thông báo, chưa đọc, quả chuông]
similar_to: []
---

# Quả chuông và tab Thông báo lệch số tin chưa đọc

Trang chủ đọc tổng `unreadCount` của tài khoản. Tab Thông báo đếm tin chưa đọc trong 50 mục mới nhất do API trả mặc định, nên bỏ sót tin cũ.

Tab dùng tổng của BE và yêu cầu tối đa 100 mục. Nguồn dữ liệu thông báo cập nhật quả chuông sau khi đọc tin hoặc đánh dấu tất cả. Nếu vẫn có tin chưa đọc ngoài danh sách, bộ lọc hiện thông tin về giới hạn 100 mục.
