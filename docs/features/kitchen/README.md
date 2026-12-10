# Kitchen Staff — màn hình Mobile

Nhân viên bếp xem **dữ liệu bếp của cơ sở mình** (thực đơn đã công bố, số suất đã xác nhận theo lớp từng bữa, định lượng) và **cảnh báo dị ứng theo món và lớp, không tên trẻ** (AUTH-05, NUT-17, NUT-23). Mỗi cơ sở dùng một tài khoản bếp và lịch sử ghi theo tài khoản đó (AUTH-21, AUTH-22). Bếp chụp ảnh mẫu bữa (NUT-16) và ghi sổ lưu mẫu (NUT-21). BE tính các số liệu App hiển thị. Các màn bếp làm lại theo BE ngày 18/11. Xem `docs/plans/completed/2026-11-18-kitchen-be-aligned.md`.

Nguồn chung: card `BE:docs/modules/nutrition.md` · flow `BE:docs/business/flows/meal-management.md` · rủi ro `BE:docs/knowledge/CROSS_MODULE_ISSUES.md` CMR-01, CMR-02.

### Trang chủ bếp + suất ăn đã xác nhận theo lớp từng bữa — **màn dữ liệu giả theo BE (18/11)**
- BE: rule NUT-01, NUT-02, NUT-03 (CONFIRMED là snapshot bất biến), NUT-17 (số bữa theo nhóm tuổi; bếp xem theo lớp từng bữa) · ADR-0005
- Endpoint BE đã có, App chưa nối: `GET /nutrition/kitchen/day` (KITCHEN_STAFF, điểm trường của tài khoản) trả `dayOff`, `menuStatus` (NONE / DRAFT / PUBLISHED), `countStatus` (NONE / PARTIAL / CONFIRMED), `confirmedAt`, thực đơn theo buổi và khối (NURSERY / KINDERGARTEN), suất đã xác nhận theo lớp từng buổi (`normal`, `substitute`), lượng thực phẩm cả ngày (`BE:src/main/java/com/carenest/dto/meals/KitchenDayResponse.java`).
- Đã chốt 28/10: mỗi cơ sở bếp riêng, tài khoản bếp gắn một cơ sở (AUTH-05, AUTH-22; đóng P-06) · PHT cơ sở xác nhận số suất, HT thay khi vắng (NUT-02; đóng P-05). Vẫn hiển thị theo dữ liệu BE, không hard-code cơ sở.
- Chỉ hiển thị MealCount **CONFIRMED**; DRAFT và số đang chờ xác nhận lại không phải số để nấu. Thay đổi chỉ qua PHT mở lại điểm danh rồi xác nhận lại (ATT-08, NUT-03, NUT-04) ⇒ không có banner "chờ duyệt" (bỏ 18/11).
- Trang chủ bếp (canvas "Trang chủ bếp (theo BE)", user duyệt 18/11) hiển thị ngày và điểm trường. Thẻ "Số suất đã chốt" hiện số theo bữa, nhãn "PHT xác nhận hh:mm" và nút "Xem theo lớp". Ngày chưa xác nhận hiện "Chưa có số suất đã chốt hôm nay". "Việc hôm nay" gồm Ảnh mẫu bữa ăn, Sổ lưu mẫu và Hủy mẫu. "Xem nhanh" dẫn tới Suất ăn theo lớp, Lượng thực phẩm và Thực đơn tuần. Ngày nghỉ hiện "Hôm nay trường nghỉ".
- Màn "Suất ăn theo lớp" (`/kitchen/meals`) có bộ chọn bữa Phụ sáng / Trưa / Chiều, tổng suất và bảng một cột suất cho từng lớp. Bữa phụ sáng hiện ghi chú dành cho Nhà trẻ. Bảng dành cho bếp chỉ xem và không hiện tên trẻ.
- Lớp dữ liệu tổng hợp "Việc hôm nay" từ trạng thái ảnh mẫu và sổ lưu mẫu. Cảnh báo dị ứng được hiển thị ở tab Thực đơn theo dữ liệu BE trả.

### Thực đơn đã công bố
- BE: rule NUT-08 (PHT dinh dưỡng công bố; đã công bố không sửa), NUT-13 (một thực đơn chung hai cơ sở; nhà trẻ khác mẫu giáo, các lứa mẫu giáo cùng món khác định lượng; bộ 4 tuần xoay vòng — đóng P-07)
- Ảnh đã đăng hiện bên dưới món của từng bữa, theo ngày đang chọn và điểm trường của tài khoản. Dùng `GET /nutrition/meal-photos?date` và endpoint tải nội dung của ảnh mẫu. Đăng hoặc xóa ảnh trên cùng thiết bị sẽ làm mới tab Thực đơn.
- AI chỉ tạo MealPlan (thực đơn) DRAFT — bếp không thấy DRAFT.
- Tab Thực đơn (`features/kitchen/kitchen_menu`) có dải ngày Thứ Hai–Thứ Sáu và món theo bữa, khối Nhà trẻ / Mẫu giáo từ `GET /nutrition/kitchen/day?date`. Tuần chưa công bố hiện "Thực đơn tuần này chưa công bố". Món có cảnh báo dị ứng hiển thị số trẻ và các lớp theo phản hồi BE (NUT-23). `SchoolMenuScreen` dùng cho màn Phó HT xem thử.

### Lượng thực phẩm cần trong ngày (hàng tươi / hàng khô) — **màn dữ liệu giả theo BE (18/11)**
- BE: rule NUT-06, NUT-07 (công thức: `BE:docs/business/BUSINESS_RULES.md`), NUT-10, NUT-18 (gam/trẻ theo nhóm tuổi — đóng P-10)
- Endpoint BE đã có, App chưa nối: `foods` trong `GET /nutrition/kitchen/day` = thực phẩm, kho (FRESH / DRY), số lượng cả ngày theo đơn vị gốc, đã cộng thải bỏ; rỗng khi ngày nghỉ, thực đơn chưa công bố hoặc chưa có suất đã xác nhận. Đơn vị mua (`purchaseUnit`) để lớp dữ liệu quy đổi khi hiển thị.
- Màn "Lượng thực phẩm" (`/kitchen/quantities`): thẻ "Hàng tươi" và "Hàng khô" (nhãn như web), mỗi dòng thực phẩm — số lượng; không tính lại ở client. Kho khô, kiểm nhận hàng tươi, NCC: PHT ghi trên Web (NUT-11, NUT-12, ADR-0009) — không có trên App bếp, đã bỏ banner và nút phiếu xuất kho (18/11).

### Trạng thái nấu + bàn giao suất — **REMOVED ở BE (28/10), đã bỏ khỏi App bếp (18/11)**
- BE: rule NUT-14, NUT-15 REMOVED — không theo dõi trạng thái nấu, không ghi bàn giao; bếp chia suất theo danh sách lớp. NUT-16 CONFIRMED: chỉ bếp chụp ảnh mẫu (mục dưới).
- 18/11 (user "làm tiếp cho xong luôn màn bếp"): bỏ route `/kitchen/cooking` và thẻ tiến độ nấu trên Trang chủ bếp. Code `features/kitchen/cooking_status` còn giữ vì màn Phó HT / HT chỉ có ở bản debug (V05, tổng quan HT) còn dùng; bỏ cùng các màn đó.

### Nhận nguyên liệu + báo thiếu thực phẩm — **đã bỏ khỏi App (18/11)**
- BE (28/10): bếp không ghi nhận hàng — PHT nhập kho khô và ghi kiểm nhận hàng tươi trên Web (NUT-11, NUT-12, ADR-0009); thiếu nguyên liệu hoặc thiếu/thừa suất báo PHT qua Zalo/điện thoại, hệ thống không ghi (NUT-22).
- 18/11: xoá màn K05 Nhận nguyên liệu, K06 Báo thiếu (`features/kitchen/ingredient_receipt`) và route `/kitchen/receipts`, `/kitchen/receipts/shortage` (user "làm tiếp cho xong luôn màn bếp").

### Ảnh mẫu theo bữa
- BE: rule NUT-16 (bếp chụp ảnh mẫu mỗi bữa trên App, dùng chung toàn trường, phụ huynh xem trong thực đơn ngày — PAR-01; khung giờ đăng do HT cấu hình, ngoài khung thì chặn), NUT-17 (số bữa theo nhóm tuổi), NUT-21 (ghi sổ lưu mẫu thức ăn mỗi bữa) · PENDING P-26 (mẫu sổ) · ADR-0009
- Bếp chọn **Chụp thêm** trong giờ đăng để lưu nhiều ảnh của cùng một bữa. Mỗi ảnh có giờ đăng riêng. Tiến độ trong ngày đếm số bữa có ảnh. Bữa cần chụp = bữa trong thực đơn đã công bố hoặc sổ báo ăn hôm nay.
- Màn "Ảnh mẫu bữa ăn" (`/kitchen/photos`) đếm các bữa đã có ảnh trên BE. Khi BE trả 503/8010, app hiện thông báo kho tệp chưa được cấu hình và giữ ảnh để thử gửi lại trong giờ. Nếu BE đã nhận ảnh nhưng lần tải danh sách tiếp theo lỗi, nút Thử lại chỉ tải dữ liệu.
- Hết giờ mà bữa chưa có ảnh: **chỉ báo đỏ**, không đăng bù (user chốt 18/11; BE chặn ngoài giờ — NUT-16). HT chưa đặt giờ đăng cho bữa: thẻ chìm "Chưa có giờ đăng", nhắc báo Hiệu trưởng đặt trong Cấu hình thời gian. Ngày nghỉ: "Hôm nay trường nghỉ".
- Trang chủ bếp dùng giờ Việt Nam hoặc giờ Dev Mode và mốc mở ảnh của từng bữa để nhắc ghi mẫu. Ví dụ lúc 08:00, nếu bữa sáng đã gửi và bữa trưa chưa tới, ảnh báo “Đã gửi ảnh”, sổ báo “Chờ duyệt” hoặc “Đã duyệt” theo bản ghi. Bếp vẫn có thể chủ động ghi sổ sớm.
- Phụ huynh xem ảnh bữa của điểm trường bé trong Thực đơn tuần — chờ BE API phụ huynh (đề xuất Thắng mục 4).
- Nối BE (plan `docs/plans/active/2026-11-25-kitchen-api-integration.md`): `GET /nutrition/meal-photos?date`, `POST /nutrition/meal-photos?session=` multipart `file`, `GET /nutrition/meal-photos/{id}/content` (ảnh giữ trong bộ nhớ, không lưu ra máy), `GET /nutrition/meal-photo-windows`.
- Camera (user duyệt `image_picker` 17/11): nút mở app camera của máy, camera sau, ảnh thu nhỏ cạnh dài 1600 px, JPEG chất lượng 80 (`data/image_picker_camera.dart`). Ảnh vừa chụp hiện ngay trong lưới ảnh của bữa; huỷ chụp thì không đăng; không mở được camera thì báo kiểm tra quyền camera; đăng lỗi thì giữ ảnh (ô viền đỏ "Chưa đăng") và có nút "Đăng lại ảnh" gửi lại đúng ảnh đó (CODING_GUIDE §7.1). Nguồn giả giữ ảnh trong bộ nhớ, mất khi đóng app.
- Chưa làm: phục hồi ảnh khi Android huỷ Activity lúc mở camera (`retrieveLostData`) — máy yếu có thể mất ảnh vừa chụp, bếp chụp lại; nén theo giới hạn upload của BE (chưa chọn gói nén); xoá ảnh chụp nhầm.
- Ý cũ 13/10 (PROPOSED, chưa chốt): giáo viên chụp khay khi bếp giao tới lớp; BE NUT-16 chỉ ghi bếp chụp.
- BE chưa trả tên điểm trường cho bếp ⇒ ẩn nhãn điểm trường ở phiên thật (đề xuất Thắng mục 2).

### Sổ lưu mẫu thức ăn

- NUT-21 và P-26 đã chốt. Bếp ghi lưu mẫu mỗi bữa và ghi hủy từ mốc đủ 24 giờ. Người có quyền `FOOD_SAFETY_APPROVE` duyệt cả hai bước trên Web.
- `/kitchen/samples` có các tab Bữa trưa, Bữa xế và Cần hủy. Tab Phụ sáng xuất hiện khi bữa có trong thực đơn công bố hoặc sổ hôm nay. Việc Hủy mẫu trên Trang chủ mở thẳng tab Cần hủy.
- Danh sách gom theo bữa và mở một món mỗi lần. Dụng cụ chứa và nhiệt độ điền từ mẫu gần nhất. Thanh tiến độ đếm các món đã nhập đủ ba ô. Bản đã ghi có giờ lấy mẫu, giờ đủ 24 giờ và trạng thái duyệt. Nút sửa theo cờ `editable` và gửi đúng ID bản ghi. App dùng trạng thái Chưa ghi cho bữa có món chưa được lưu. BE lưu mẫu chưa quy định giờ mở theo bữa.
- Dữ liệu lấy từ `GET /nutrition/kitchen/day` và `GET /nutrition/food-samples`. Khi tạo hoặc sửa mẫu, ba trường giới hạn 50 / 100 / 50 ký tự cho khối lượng, dụng cụ và nhiệt độ. Bỏ `sampledAt` để BE ghi giờ tạo và giữ giờ khi sửa. Lỗi lưu giữ nội dung đã nhập. Khi ghi thành công, app nhận bản cập nhật từ chính phản hồi ghi.
- Tab Cần hủy liệt kê mẫu ngày trước chưa hoàn tất hủy trong phạm vi đang tải. App khóa nút trước `disposableFrom`, dùng giờ thiết bị hoặc giờ Dev Mode khi chạy local để hiển thị. BE quyết định khi nhận `POST /nutrition/food-samples/{id}/dispose`. Sau xác nhận, hiển thị giờ BE ghi và trạng thái chờ duyệt. Hệ thống hiển thị lỗi BE tại thẻ nếu gửi quá sớm hoặc biên bản đã ký.

### Dị ứng cần cho nấu
- Quy tắc BE gồm HLT-06 (phụ huynh khai dị ứng khi nhập học), AUTH-05 và NUT-23. Mức nhẹ/nặng dùng để tham khảo trong hồ sơ.
- Bếp thấy cảnh báo dị ứng và số trẻ dị ứng theo món và lớp, không tên trẻ. Cảnh báo dùng chữ và biểu tượng. Số suất đã xác nhận hiển thị riêng.

### Thay đổi số suất sau xác nhận — **đã chốt (đóng P-04)**
- BE: rule ATT-03, ATT-07, ATT-08, NUT-03, NUT-04, NUT-22. Không bổ sung suất cho trẻ muộn; thay đổi chỉ qua PHT mở lại điểm danh rồi xác nhận lại; bếp làm theo số đã xác nhận lại. Thiếu/thừa thực tế báo qua Zalo, hệ thống không ghi.
- APP hiển thị số BE trả; không tự cộng/trừ vào số đã chốt. Push báo số đã xác nhận lại: chỉ deep link (`docs/integration/PUSH_NOTIFICATION.md`).

## Known pitfalls
- Chưa có. Thêm 1 dòng/bẫy, link incident (`docs/knowledge/incidents/`).
