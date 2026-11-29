# Issue Index — CareNest_APP

Search đầu tiên khi gặp bug, crash, lỗi build/thiết bị, case lạ trên Mobile. Grep chuỗi lỗi nguyên văn, màn hình, role, HTTP status, `Android|iOS`, từ khóa VN/EN (vd. `Network request failed`). 1 issue = 1 dòng, **kể cả bug đang mở** (`open`). Chi tiết và các cách đã thử nằm trong `incidents/<ID>.md`. Cách ghi: `.ai/workflows/update-knowledge.md` T2. Lỗi contract/nghiệp vụ: grep thêm `BE:docs/knowledge/ISSUE_INDEX.md`.

ID: `APP-BUG-` (code) · `APP-CASE-` (edge case nghiệp vụ/UX) · `APP-ENV-` (build/thiết bị/môi trường) · `APP-CTR-` (lệch contract BE), dạng `<loại>-YYMMDD-<slug>` (vd. `APP-BUG-261004-attendance-double-submit`). Status: `open` | `workaround` | `fixed`.

| ID | Màn hình/feature | Triệu chứng (từ khóa + chuỗi lỗi + thiết bị/OS) | Root cause (1 câu, `?` nếu chưa rõ) | Status |
| --- | --- | --- | --- | --- |
| [APP-BUG-261130-pwa-login-redirect](incidents/APP-BUG-261130-pwa-login-redirect.md) | PWA đăng nhập | iPhone chuyển sang Keycloak thay vì form App | App chỉ chọn gateway cho Android | fixed |
| APP-ENV-261008-verify-quoted-bat | harness verify | `node scripts/verify.mjs` Windows: "The system cannot find the path specified." khi gọi flutter/dart | cmd + tên `.bat` trong ngoặc kép làm `%~dp0` sai | fixed |
| APP-ENV-261008-flutter-sdk-mismatch | toolchain | Windows: Dart 3.11.5, version solving failed; SDK mới: lockfile không khớp | Đã đồng bộ 5 package và verify PASS với SDK mới; IDE/PATH mặc định còn cần chọn SDK mới | workaround |
| APP-ENV-261117-kotlin-ic-cross-drive | build Android | `flutter build apk` Windows: `:image_picker_android:compileDebugKotlin` / `:url_launcher_android:compileDebugKotlin` "Could not close incremental caches", "Daemon compilation failed" | Kotlin incremental compilation hỏng khi project (ổ D:) và Pub cache (ổ C:) khác ổ; tắt bằng `kotlin.incremental=false` | fixed |
| APP-BUG-261118-setstate-future-retry | màn có "Thử lại" (Bé của tôi, bếp Suất ăn, các màn quản lý) | debug/widget test: bấm "Thử lại" không tải lại, "setState() callback argument returned a Future." | Closure mũi tên `setState(() => _future = load())` trả Future; dùng thân khối | fixed |
| APP-BUG-261014-greeting-bell-semantics-merge | parent-home | Trình đọc màn hình: lời chào + chuông gộp một nút, mất "Thông báo, N chưa đọc" sau khi bỏ hero | `Semantics(header/button)` thiếu `container: true` nên gộp vào nút cha chung | fixed |
| [APP-CTR-261128-leave-preview-cutoff-code](incidents/APP-CTR-261128-leave-preview-cutoff-code.md) | Xin nghỉ cho bé | Sau giờ chốt, form cũ vẫn mở Cả ngày và Buổi sáng | BE chuyển trường hợp đã chốt từ 4021 sang 4017 | fixed |
| [APP-CASE-261128-leave-confirmed-meal-count](incidents/APP-CASE-261128-leave-confirmed-meal-count.md) | Gửi/hủy đơn nghỉ | Preview thành công, ghi đơn có thể bị từ chối mã 6005 | BE kiểm lại sổ suất đã xác nhận khi ghi | fixed |
| [APP-CTR-261128-teaching-activities-week-response](incidents/APP-CTR-261128-teaching-activities-week-response.md) | Trang chủ và Lịch hoạt động giáo viên | Không tải được dù API trả HTTP 200 | App ép dữ liệu tuần thành danh sách thay vì đọc trường `days` | fixed |
| [APP-CTR-261128-teacher-menu-dish-names](incidents/APP-CTR-261128-teacher-menu-dish-names.md) | Thực đơn giáo viên | Món ăn hiện nguyên dữ liệu `{name, allergens}` | App chuyển toàn bộ đối tượng món thành chuỗi khi dựng danh sách tên món | fixed |
| [APP-CTR-261129-daily-health-temperature-required](incidents/APP-CTR-261129-daily-health-temperature-required.md) | Sức khỏe trong ngày | APP cho lưu thân nhiệt rỗng; BE trả HTTP 400 “Vui lòng nhập thân nhiệt” | Form giữ quy tắc cũ coi thân nhiệt là tùy chọn dù DTO BE đã `@NotNull` | fixed |
| [APP-BUG-261129-bottom-system-inset](incidents/APP-BUG-261129-bottom-system-inset.md) | Bố cục app, Đánh giá | Nội dung ở cuối trang có thể bị thanh điều hướng Android che khi cuộn hết | Khung điều hướng chung chưa chừa vùng an toàn đáy cho màn hình dùng lề cuộn riêng | fixed |
