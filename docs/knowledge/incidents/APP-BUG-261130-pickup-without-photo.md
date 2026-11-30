---
id: APP-BUG-261130-pickup-without-photo
type: bug
roles: [teacher]
screens: [pickup]
platforms: [both]
be_refs: [PCK-02, PCK-04]
status: fixed
date: 2026-11-30
keywords: [trả trẻ, thiếu ảnh, gọi phụ huynh]
similar_to: []
---

# Nút chính Trả trẻ bị khóa khi thiếu ảnh

Mở chi tiết trẻ đang chờ đón có phụ huynh chưa có ảnh. Dock chỉ mở khi đã chọn người có ảnh, trong khi thao tác ghi cuộc gọi nằm cuối danh sách.

## Nguyên nhân và cách sửa

Dock hiện **Xác nhận qua điện thoại** khi không đối chiếu được ảnh. Giáo viên ghi nội dung cuộc gọi rồi chọn kết quả. Giờ trả lấy từ BE khi lưu.

Điểm bấm trên ảnh giữ chỗ từng bị vô hiệu hóa vì không có URL ảnh. Nay chạm ảnh giữ chỗ mở phần ghi kết quả cuộc gọi của phụ huynh đã chọn và hiển thị nút gọi số đó.

## Kiểm thử hồi quy

`pickup_list_screen_test.dart` kiểm tra chạm ảnh giữ chỗ mở xác nhận qua điện thoại, yêu cầu ghi chú và gửi `PHONE_CONFIRMED` khi giáo viên xác nhận trả.
