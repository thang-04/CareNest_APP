# Teacher — màn hình Mobile

Giáo viên chỉ truy cập **lớp được phân công** (`BE:` AUTH-03, scope do BE kiểm tra). Teacher dùng cả Web và App; điểm danh chủ yếu trên App (ATT-01), màn hình mobile ưu tiên nhập nhanh tại lớp. Tổ trưởng chuyên môn là phân công trên tài khoản GV, không phải role đăng nhập (AUTH-23). App tập trung thao tác tại lớp: **điểm danh, sức khỏe/cân đo, trả trẻ**; đánh giá và nội dung còn lại ưu tiên chỉ xem (user chốt 16/11/2026). Soạn kế hoạch giáo dục làm trên Web (EDU). GV cũ được xem lại lớp/năm học từng dạy, chỉ đọc (AUTH-03 mở rộng — BE chưa code).

### Chọn lớp / ngày
- BE: card `BE:docs/modules/school-structure.md`, `BE:docs/modules/identity-access.md` · rule AUTH-03
- Endpoint: chưa có

### Trang chủ giáo viên
- Giao diện (user 16–17/11/2026, `DESIGN.md`): lời chào → thẻ lớp nổi bật → hạn điểm danh → `Cần làm` gồm tối đa 3 lối chính **Điểm danh / Sức khỏe / Trả trẻ** → `Xem nhanh` cho đơn nghỉ, đánh giá và thực đơn đã công bố. Ít chữ, danh sách dọc, vùng chạm ≥48; sức khỏe gom kiểm tra đầu ngày và cân nặng/chiều cao.
- Vòng tiến độ cần **số bé đã điểm danh** do BE trả (`attendanceRecorded` ở `TeacherToday`, chưa có trong contract) ⇒ đề xuất khi viết endpoint trang chủ GV; APP không tự đếm. Không có số ⇒ không vẽ vòng.
- Khi quay lại từ Điểm danh hoặc Trả trẻ, Trang chủ đọc lại sổ để cập nhật thẻ lớp và mục Cần làm. Xem [lỗi số điểm danh cũ](../../knowledge/incidents/APP-BUG-261130-teacher-home-attendance-refresh.md).

### Điểm danh + nhiệt độ đầu ngày (nhập hàng loạt)
- Mục đích: nhập Có mặt / Vắng cho cả lớp/ngày cùng lúc. Theo yêu cầu APP ngày 16/11/2026, màn chính giữ hai lựa chọn như Web và có nút mở màn `Trẻ tham gia ăn`: trẻ Có mặt mặc định có ăn, GV có thể bỏ chọn nếu trẻ vẫn đi học nhưng hôm đó không ăn; trẻ Vắng tự động không ăn. Vắng có phép tự động khi phụ huynh đã gửi đơn nghỉ, còn lại không phép (ATT-04, ATT-09). Khi nhận trẻ, GV đo nhiệt độ mọi trẻ và nhập cùng màn điểm danh; không chụp ảnh trẻ, dặn dò miệng của phụ huynh không ghi (HLT-07).
- BE: card `BE:docs/modules/attendance.md`, `BE:docs/modules/health.md` · flow `BE:docs/business/flows/attendance.md` · rule ATT-01, ATT-02, ATT-03, ATT-06, ATT-07, ATT-08, ATT-09, HLT-07
- App đọc và lưu điểm danh qua `GET|PUT /classes/{classId}/attendance` theo ngày. Đổi ngày khi còn bản nháp có bước xác nhận.
- Nút **Lưu điểm danh và suất ăn** trên màn `Trẻ tham gia ăn` lưu ngay cả lựa chọn bữa và điểm danh đang nhập. Khi lưu thành công, App tải lại số suất của lớp. Xem [lỗi lựa chọn bữa chưa được gửi](../../knowledge/incidents/APP-BUG-261130-meal-choices-not-saved.md).
- ATT-02a, ATT-12: giáo viên chọn từng bữa hoặc không ăn. App gửi `false` cho các bữa đã tắt vì map rỗng dùng lựa chọn mặc định. Nghỉ chiều còn hiệu lực giới hạn các bữa của buổi sáng và dùng lựa chọn ăn của phụ huynh làm mặc định. Nghỉ sáng đã được ghi có phép có thể chỉnh bữa xế trước giờ chốt mà giữ nguyên trạng thái.
- PCK-04: trả sớm có thể tính nửa ngày chuyên cần và giữ các bữa đã lưu. Trước giờ chốt, màn chọn bữa vẫn hiện đủ bữa của lớp nếu không có đơn nghỉ nửa ngày còn hiệu lực. Xem [lỗi ẩn bữa sau khi trả sớm](../../knowledge/incidents/APP-BUG-261130-early-pickup-meal-visibility.md).
- ATT-13: nút **Đã đến** gọi `POST /classes/{classId}/attendance/children/{childId}/arrived` khi khung chiều theo BE đang mở hoặc ngày được mở lại. Khi ngày được mở lại, dòng vắng sáng không phép đã ghi có mặt chiều có nút **Có mặt cả ngày** gọi `/full-day-present`. Hai thao tác này giữ nguyên suất ăn.
- ATT-02a, ATT-07: **Sửa bữa ăn** sau giờ chốt dùng `/meal-participation` cho từng trẻ đã có mặt hôm nay khi lớp được mở lại. App dùng trạng thái ngày và giờ trường do BE trả. Khi số suất đã xác nhận hoặc phiếu bếp đã ký, app hiển thị lỗi BE.
- PENDING: P-20 (trẻ có đơn nghỉ vẫn đến lớp) · P-21 (danh sách triệu chứng chọn nhanh) · P-22 (trẻ có dấu hiệu bất thường có nhận không) · P-23 (mức ưu tiên Capstone của sức khỏe đầu ngày).
- Không: tự tính số suất từ số trẻ có mặt (NUT-01 — BE làm).
- Mockup T02 (user 2026-10-13): mỗi bé hai nút Có mặt / Vắng; bé có đơn nghỉ bấm "Vắng" vẫn là có phép (ATT-04); báo ăn mặc định "có ăn", bấm tên bé để đổi. Mockup có "Ăn 1 bữa · Trưa" (báo ăn theo từng bữa) — BE đã bỏ báo ăn riêng từ 28/10, xem Lệch BE bên dưới.
- Số suất (user 28/11/2026): màn điểm danh hiện thẻ "Suất ăn của lớp" từ `GET /meal-counts/class?classId=&date=` như Web — mỗi bữa số suất và trạng thái sổ do BE trả; APP không tự đếm, lỗi tải thì ẩn thẻ.

### Đánh giá trẻ (chỉ xem)
- BE: card `BE:docs/modules/learning-observation.md` · flow `BE:docs/business/flows/child-observation.md` · rule OBS-01, OBS-02, OBS-07, OBS-10, OBS-12, OBS-13
- Hồ sơ phát triển của từng trẻ đọc từ `GET /assessment/children/{childId}/development?start=&end=`. Gửi đủ hai mốc ngày theo năm đang chọn. Xem [lỗi thiếu khoảng ngày](../../knowledge/incidents/APP-CTR-261130-teacher-evaluation-date-range.md).
- PENDING: P-11 — tiêu chí + thang giá trị là **data từ BE**, không enum cứng trong APP.
- App giáo viên có ba bộ lọc ngắn `Ngày / Tuần / Định kỳ`. Chạm trẻ ở tab nào thì màn chi tiết chỉ hiện đúng loại đó, không trộn nội dung tab khác. `Định kỳ` chỉ gồm cuối chủ đề, học kỳ và cuối năm khi BE có dữ liệu; không có đánh giá tháng. Danh sách và chi tiết chỉ xem, không có nút lưu hay sửa.
- Chi tiết ngày hiện kết quả các mặt, nhận xét riêng, lưu ý sức khỏe/hành vi và `classComment` — nhận xét chung của lớp. Chi tiết tuần hiện `WeeklyCommentChildRow.content`; chi tiết định kỳ dùng cuối chủ đề `ThemeEvaluationResponse`, học kỳ `SemesterAssessmentResponse` và cuối năm. APP không tự suy diễn nhận xét.
- Mockup T04 / T04.1: danh sách bé (đã / chưa đánh giá, bé vắng không cần), màn một bé với 3 tiêu chí + ghi chú cho phụ huynh + "Gắn cờ: Hành vi tốt" (phiếu bé ngoan OBS-10). Bỏ thẻ "Giáo án đã duyệt"; dòng hoạt động trong ngày lấy từ kế hoạch ngày (OBS-07).
- Lệch BE (29/10): mock 3 tiêu chí; BE có 7 mặt, mức Đạt / Cần cố gắng / Chưa đạt, mọi trẻ có mặt mặc định "bình thường" (OBS-01, OBS-02); hết ngày thì khóa (OBS-12). Phiếu bé ngoan: GV tự chọn trẻ, hệ thống không gợi ý (OBS-10) — APP không tự đếm cờ, ngày đi học.

### Báo sự cố CSVC — **REMOVED ở BE (29/10)**
- BE: FAC-01..04 REMOVED (Report 1 v2, khảo sát team 27/10, user chốt 29/10). Không làm màn này.

### Báo nghỉ của lớp (chỉ xem)
- BE: flow `BE:docs/business/flows/leave-request.md` · rule ATT-05, ATT-04
- GV xem thông báo nghỉ của trẻ trong lớp được phân công; **không có bước duyệt**. GV không tạo đơn thay phụ huynh (ATT-05, chốt 27/10).
- Mockup T03: lọc "Hôm nay & sắp tới" / "Tất cả", badge Mới / Đã xem, nút "Đánh dấu đã xem" (ghi nhận, không duyệt). Danh sách gồm cả trẻ **vắng không đơn** kèm ghi chú GV đã gọi phụ huynh ⇒ BE chưa có bản ghi này, đề xuất BE.

### Nhận suất ăn từ bếp — **REMOVED ở BE (28/10)**
- BE: rule NUT-15 · flow `BE:docs/business/flows/meal-management.md` (bàn giao suất). GV xác nhận số suất nhận; thiếu/sai ⇒ bếp bàn giao lại.
- BE 28/10: NUT-15 REMOVED — không ghi nhận bàn giao, bếp chia suất theo danh sách lớp; GV không cần cảnh báo dị ứng khi chia ăn (NUT-23). Không làm màn này.

### Nhận xét định kỳ — chỉ nếu được yêu cầu trên mobile
- BE: card `BE:docs/modules/learning-observation.md` · rule OBS-04, OBS-05, OBS-06, AI-01..03, AI-07
- AI draft hiển thị rõ là bản nháp; luồng phải chạy khi AI tắt. GV xác nhận là xong, không có bước BGH duyệt (OBS-05); App giáo viên chỉ xem tuần/cuối chủ đề/học kỳ/cuối năm, không hiển thị kỳ tháng. Mẫu của trường: P-30.

### Thực đơn (chỉ xem)
- BE: rule NUT-36, NUT-16, NUT-23 · `GET /classes/{classId}/menu?weekStart=` · ảnh `GET /classes/{classId}/meal-photos/{photoId}/content`.
- User 29/11 (Cần ủy quyền): giống thực đơn phụ huynh, dùng chung `WeeklyMenuScreen`: chuyển tuần, dải ngày, thẻ từng bữa, mỗi món một dòng kèm chất gây dị ứng, ảnh bếp đăng. Không có cảnh báo theo trẻ; không thao tác sửa/xác nhận. Mở từ `Xem nhanh` trên trang Hôm nay.
- Món lấy từ `dishes[].name`. Xem [lỗi hiển thị dữ liệu món](../../knowledge/incidents/APP-CTR-261128-teacher-menu-dish-names.md).

### Khen thưởng (chỉ xem)
- Mở từ `Xem nhanh`, gồm hai tab `Phiếu bé ngoan / Đề xuất`; hiển thị phiếu tuần, phiếu tháng và trạng thái/danh hiệu đề xuất theo từng trẻ.
- Mapping theo BE `TicketBoardResponse`, `TicketSummaryResponse` và `RewardClassDetail`; thao tác phát phiếu, lập/gửi đề xuất vẫn thực hiện trên Web ở giai đoạn UI App hiện tại.

### Cân đo, sức khỏe trong ngày
- BE: card `BE:docs/modules/health.md` · flow `BE:docs/business/flows/health-check.md` · rule HLT-01 (mặc định 3 lần/năm, BE cấu hình — không hard-code chu kỳ), HLT-09 (GV cân đo lớp mình), HLT-10 (BE phân loại theo WHO, GV chỉnh kèm lý do), HLT-11 (phụ huynh thấy sau công bố), HLT-13 (sửa số đo kèm lý do, có lịch sử), HLT-14 (sức khỏe trong ngày: triệu chứng, xử trí, báo phụ huynh ngay). Nhiệt độ đầu ngày không thuộc màn này (HLT-07, mục Điểm danh).
- App T07 / T07.1 (user 16/11/2026): danh sách đã/chưa đo; GV nhập chiều cao **40,0–150,0 cm** và cân nặng **3,0–60,0 kg** theo `HealthMeasurementRequest`; ghi chú tối đa 500 ký tự. Sửa số đo bắt buộc lý do tối đa 300 ký tự (HLT-13). Lưu là công bố ngay (HLT-11), không có công tắc công bố. "Kết quả" do BE trả; APP không tự phân loại/chẩn đoán.
- Màn Sức khỏe là điểm vào chung: kiểm tra đầu ngày + lối `Cân nặng & chiều cao`; dữ liệu giả hiện sau interface nguồn dữ liệu cho tới phase nối API thật.
- Known pitfall: mỗi lần ghi sức khỏe trong ngày bắt buộc có thân nhiệt 20,0–45,0 °C; domain vẫn cho đọc `null` để tương thích dữ liệu cũ nhưng form không được gửi rỗng (`APP-CTR-261129-daily-health-temperature-required`).
- Known pitfall: "hôm nay" của màn sức khỏe lấy từ `day.today` của BE, không lấy ngày máy; lệch ngày làm mất form nhập (`APP-BUG-261220-daily-health-device-date`).

### Chụp và gửi ảnh bữa ăn — **đã bỏ (user 2026-11-17)**
- User 17/11: chỉ **bếp** đăng ảnh bữa ăn, theo nhóm tuổi (NUT-16; `docs/features/kitchen/README.md`). Màn T15/T16 của GV (mockup `docs/design/figma/teacher-15-16-meal-photo-capture-send.png`) đã xoá cả code lẫn test; GV không chụp, không gửi ảnh bữa.

### Đón trẻ + xác minh người đón
- BE: card `BE:docs/modules/attendance.md` · flow pickup của BE (chưa merge nhánh chính BE) · rule PCK-01..04, ATT-10: màn đón hiện danh sách phụ huynh/người giám hộ; người lạ ⇒ gọi phụ huynh, ghi lý do; lưu người đón, giờ đón (cả đón muộn, về sớm); báo phụ huynh. Ảnh đối chiếu: P-33.
- Mockup T05 / T06 (plan `docs/plans/completed/2026-10-13-ui-mockup-redesign.md` K4): danh sách chờ đón / đã đón, xác minh người đón đã đăng ký (ảnh, tên, SĐT), "Đúng – giao bé" ⇒ BE ghi giờ, người đón và báo phụ huynh; "Không khớp – gọi phụ huynh".
- Giáo viên chạm ảnh người đón để chọn người cần đối chiếu, rồi dùng nút **Trả trẻ**. Chạm ảnh giữ chỗ khi thiếu ảnh sẽ mở trực tiếp phần ghi kết quả và nút gọi của phụ huynh đó. Ghi nội dung cuộc gọi rồi chọn **Trả trẻ** hoặc **Không trả**. BE ghi giờ tại lúc xác nhận (PCK-04).
- Lệch BE (29/10): mock xác minh theo người đón đã đăng ký (ảnh, tên, SĐT); BE không đăng ký trước người đón hộ (PCK-03), chỉ dùng danh sách phụ huynh/người giám hộ; người lạ phải ghi lý do trước khi xác nhận (PCK-02). Ảnh người đón chỉ tải qua URL có auth; bản giả dùng icon. Gọi điện cần plugin quay số (chưa thêm).

### Lớp học (danh sách bé)
- Với lớp năm cũ, danh sách lấy từ sổ điểm danh tại `lastReadableDate` mà BE trả qua `GET /attendance/classes?schoolYearId=`. Ngày đó thuộc phân công của giáo viên.
- Mockup T09: tên, tuổi, liên hệ phụ huynh, nhãn dị ứng / chế độ ăn / nghỉ (HLT-06, AUTH-03). Mở chi tiết bé: chưa có trong mockup ⇒ "Sắp có".
- Lệch BE (28/10): nhãn chế độ ăn "Ăn 1 bữa" — BE không có chế độ ăn đặc biệt ngoài dị ứng (HLT-06) và không báo ăn theo bữa (ATT-02) — cần sửa khi tích hợp.

### Lịch hoạt động
- Mockup T10 hiển thị hoạt động từ kế hoạch ngày đã ban hành. Giáo viên soạn và duyệt kế hoạch trên Web theo OBS-07, EDU-01 và ADR-0019.
- Lịch hoạt động và Trang chủ đọc danh sách ngày trong trường `data.days` của `GET /classes/{classId}/teaching-activities`. Xem [lỗi đọc phản hồi theo tuần](../../knowledge/incidents/APP-CTR-261128-teaching-activities-week-response.md).
- Năm học đã đóng có lối **Lịch hoạt động** tại mục **Xem lại**. Màn mở ở tuần chứa ngày cuối giáo viên có quyền xem trong lớp.
- User chốt 29/11/2026: màn App chỉ liệt kê loại hoạt động và nội dung/chủ đề; không dựng mốc giờ hay trạng thái “Đang diễn ra” vì giáo án ngày không quy định giờ dạy từng hoạt động.
- Mỗi hoạt động có mục tiêu thì hiện số mục tiêu; cô chạm vào hoạt động để xem `goalNo` và nội dung các mục tiêu BE trả về. APP chỉ xem, không sửa mục tiêu.

## Known pitfalls
- Chưa có. Thêm 1 dòng/bẫy, link incident (`docs/knowledge/incidents/`).
