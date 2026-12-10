---
title: Thực đơn giáo viên giống phụ huynh, có ảnh bữa ăn
status: in-progress  # draft → approved (chỉ user duyệt) → in-progress → done | blocked | cancelled
owner: chưa chốt (BE class menu: NhữĐìnhCần; ảnh bữa và thực đơn phụ huynh: thangnd)
jira: chưa có
branch: feature/TBD-4-FE-FEAT-0-app-foundation
modules: [teacher, parent]
rules: [NUT-36, NUT-16, PAR-14, NUT-23, NUT-08, AUTH-03]
risk: high
created: 2026-11-29
updated: 2026-11-29
---
# Thực đơn giáo viên giống phụ huynh, có ảnh bữa ăn

Plan gồm cả phần BE. Đặt ở repo App vì chưa được phép sửa repo BE. Khi được duyệt, chép Phase 1 sang `BE:docs/plans/active/`.

## Context
- User yêu cầu 29/11: thực đơn role giáo viên giống hệt phụ huynh.
- Màn giáo viên dùng `SchoolMenuScreen` (`lib/routing/app_router.dart:697-706`): không chuyển tuần, không ảnh, gộp tên món một dòng, không hiện chất gây dị ứng.
- Màn phụ huynh `WeeklyMenuScreen` (`lib/features/parent/parent_menu/presentation/screens/weekly_menu_screen.dart:22`) có đủ các phần trên.
- BE `ClassMenuResponse` (`BE:dto/meals/ClassMenuResponse.java`) trả món và chất gây dị ứng, không trả ảnh.
- API tải ảnh chỉ cho `PARENT` (`BE:controller/meals/ParentMenuController.java:58-59`) hoặc HT, PHT, bếp (`BE:controller/meals/KitchenRecordsController.java:227-228`).

## Quyết định đã chốt
1. Ảnh là ảnh bếp đăng theo điểm trường, ngày, bữa (NUT-16). Giáo viên không tải ảnh lên.

## Làm rõ nghiệp vụ
- **Hiểu nghiệp vụ:** GV đang phân công xem thực đơn tuần của lớp (NUT-36, CONFIRMED, Cần duyệt 28/11). Phụ huynh xem ảnh bữa của điểm trường con học (NUT-16, PAR-14, CONFIRMED).
- **Đối chiếu thiết kế ban đầu:** NUT-36 (`BE:docs/business/BUSINESS_RULES.md:162`) không nêu ảnh bữa. Yêu cầu mới thêm ảnh, nên phải mở rộng NUT-36.
- **Ai làm nghiệp vụ này (module `meals`):**

| Phần | Tác giả theo git | Task |
| --- | --- | --- |
| Thực đơn lớp cho giáo viên (`ClassMenuController`, `ClassMenuServiceImpl`, `ClassMenuResponse`) | NhữĐìnhCần, 28/11 | G94-236 (`ce0fc7ca`) |
| Thực đơn và ảnh cho phụ huynh (`ParentMenuServiceImpl`) | thangnd, 26/11 | G94-497 (`0e064416`) |
| Ảnh bữa bếp đăng (`MealPhotoServiceImpl`) | thangnd (khóa ghi 20/11), nqtienvn (lưu tệp 12–13/11) | G94-254, G94-283, G94-326, G94-417 |

`harness.config.json` của BE không khai `ownership`, nên bảng trên suy từ git, không phải phân công chính thức. Phần cần sửa chính là của G94-236.

- **Ảnh hưởng:** `APP: Thực đơn tuần (giáo viên)`; BE thêm field `photos` và 1 API đọc; không đổi bảng DB; web không đổi. Màn thực đơn phụ huynh không đổi hành vi.

### Câu hỏi mở
- [x] Cho phép giáo viên xem ảnh bữa của điểm trường lớp mình (mở rộng NUT-36)? Đề xuất: có.
- [x] Giáo viên ẩn ảnh khi tuần chưa công bố, ngày nghỉ, ngày ngoài năm học, giống PAR-14? Đề xuất: có.
- [x] Mỗi bữa có nhiều ảnh dựa trên `V212__multiple_meal_photos.sql` (chưa commit). Phần đó vào trước plan này? Đề xuất: có.
- [x] Ai làm Phase 1? Mã Jira và nhánh: cần trước khi commit.

| Câu hỏi | Trả lời | Ai | Ngày | Rule/doc đã cập nhật |
| --- | --- | --- | --- | --- |
| GV xem ảnh, ẩn như PAR-14 | Theo đề xuất. User báo Cần ủy quyền và yêu cầu làm | user | 2026-11-29 | NUT-36, `docs/features/teacher/README.md` |
| Nhiều ảnh mỗi bữa | Làm trên phần `V212` chưa commit | agent, theo đề xuất | 2026-11-29 | — |
| Ai làm, mã Jira | Làm trên máy này; mã Jira chưa có, chưa commit | user | 2026-11-29 | — |

## Acceptance criteria
- **AC-1** (`NUT-36`): Given GV được phân công lớp và tuần đã công bố, When mở Thực đơn, Then thấy dải ngày, thẻ từng bữa, từng món một dòng kèm `Có <chất>`.
- **AC-2** (`NUT-36`): Given màn đang mở, When bấm Tuần trước / Tuần sau, Then tải đúng tuần đó.
- **AC-3** (`NUT-16`): Given bếp đã đăng ảnh cho điểm trường của lớp, When GV mở ngày đó, Then thấy mọi ảnh của bữa kèm giờ đăng, chạm để xem lớn.
- **AC-4** (`PAR-14`, `NUT-08`): Given tuần chưa công bố, ngày nghỉ hoặc ngoài năm học, Then không món, không ảnh, hiện lý do.
- **AC-5** (`AUTH-03`): Given GV không được xem lớp, hoặc ảnh của điểm trường khác, When gọi API, Then bị từ chối (`CLASS_ACCESS_DENIED` hoặc `6068`).
- **AC-6** (`NUT-23`): Màn giáo viên không có cảnh báo "bé đã khai dị ứng" và không có tên trẻ.

## Key decisions
| Quyết định | Chọn | Phương án khác | Vì sao |
| --- | --- | --- | --- |
| Giao diện App | Dùng chung `WeeklyMenuScreen`, thêm tham số cho câu chữ riêng của phụ huynh | Chép thành màn mới | Một nguồn giao diện, không lệch về sau |
| Màn `SchoolMenuScreen` | Giữ cho HT, PHT | Sửa tại chỗ | Không đổi màn của role khác |
| API ảnh | `GET /classes/{classId}/meal-photos/{photoId}/content` | Mở quyền `/nutrition/meal-photos/...` cho GV | Giới hạn theo lớp được phân công |

## Phases
### Phase 1 — BE trả ảnh cho thực đơn lớp
- Files (`BE:`): M `dto/meals/ClassMenuResponse.java` · M `service/meals/ClassMenuService.java` · M `service/meals/impl/ClassMenuServiceImpl.java` · M `controller/meals/ClassMenuController.java` · C `src/test/java/com/carenest/service/meals/impl/ClassMenuIntegrationTest.java` · M `docs/api/openapi.yaml` · M `docs/business/BUSINESS_RULES.md` · M `docs/modules/nutrition.md`
- Steps:
  1. Viết test cho AC-3, AC-4, AC-5.
  2. Thêm `photos` (`photoId`, `uploadedAt`) vào `ClassMenuMeal`. Bữa chỉ có ảnh, chưa có món, vẫn trả về (giống `ParentMenuServiceImpl`).
  3. Thêm API tải ảnh. Chỉ trả ảnh đang hiện trong tuần của lớp.
  4. Cập nhật `openapi.yaml` và rule NUT-36.
- Tests: AC-3, AC-4, AC-5 → `ClassMenuIntegrationTest`
- Exit: `node scripts/verify.mjs` trong repo BE pass. `openapi.yaml` hiện còn thiếu API `weekly-comments/{commentId}/data`, phải bổ sung thì snapshot mới khớp.
- **Dừng chờ user review.**

### Phase 2 — App dùng màn phụ huynh cho giáo viên
- Files: M `lib/features/shared/school_menu/data/live_teacher_menu_source.dart` · M `lib/features/parent/parent_menu/presentation/screens/weekly_menu_screen.dart` · M `lib/features/parent/parent_menu/data/fake_weekly_menu_source.dart` · M `lib/routing/app_router.dart` · M `lib/routing/teacher_sources.dart` · M `test/features/teacher/live/live_teacher_sources_test.dart` · C `test/features/teacher/menu/teacher_menu_screen_test.dart` · M `docs/features/teacher/README.md` · M `docs/integration/BE_API_INDEX.md`
- Steps:
  1. Viết test cho AC-1, AC-2, AC-6.
  2. `LiveTeacherMenuSource` triển khai `WeeklyMenuSource` (id là `classId`).
  3. `WeeklyMenuScreen` nhận tham số cho câu "Bé chưa học ngày này" và dòng chú thích cuối.
  4. Route `teacherMenu` dùng `WeeklyMenuScreen`, đổi lớp thì tạo lại màn.
- Tests: AC-1, AC-2, AC-6 → `teacher_menu_screen_test.dart`; ánh xạ ảnh → `live_teacher_sources_test.dart`
- Exit: `node scripts/verify.mjs` → `VERIFY PASS full`, skip 0
- **Dừng chờ user review.**

## Test matrix
| AC | Rule | Test (tầng) | Phase | Kết quả |
| --- | --- | --- | --- | --- |
| AC-1 | NUT-36 | `teacher_menu_screen_test.dart` (widget) | 2 | đạt 29/11 |
| AC-2 | NUT-36 | `teacher_menu_screen_test.dart` (widget) | 2 | đạt 29/11 |
| AC-3 | NUT-16 | `ClassMenuIntegrationTest` (integration) | 1 | đạt 29/11 |
| AC-4 | PAR-14, NUT-08 | `ClassMenuIntegrationTest` (integration) | 1 | đạt 29/11 |
| AC-5 | AUTH-03 | `ClassMenuIntegrationTest` (integration) | 1 | đạt 29/11 |
| AC-6 | NUT-23 | `teacher_menu_screen_test.dart` (widget) | 2 | đạt 29/11 |

## Rủi ro & rollback
| Rủi ro | Tác động | Giảm thiểu | Rollback |
| --- | --- | --- | --- |
| GV xem được ảnh điểm trường khác | Lộ ảnh ngoài phạm vi | Test AC-5; kiểm theo lớp được phân công | Gỡ API mới |
| Sửa màn phụ huynh làm đổi hành vi | Phụ huynh thấy sai | Giá trị mặc định giữ câu chữ cũ; chạy test phụ huynh | Revert Phase 2 |
| Đè phần chưa commit trong BE và App | Mất việc đang dở | Tắt phiên Codex trước khi sửa | Không dùng lệnh git phá hủy |

## Validation log
- [x] Khẳng định về code có `file:line`
- [x] Đổi contract ⇒ consumer cụ thể: App màn Thực đơn tuần của giáo viên; tìm trong `src` của repo web (`CareNest_FE`, `fe-school-year-scope`) không thấy lời gọi `GET /classes/{classId}/menu`
- [x] Mỗi AC có test; mỗi phase có Exit = lệnh + kết quả mong đợi
- [x] >8 file: 2 phase tách theo repo (BE trước, App sau)
- [x] Không dùng rule PENDING/OPEN như đã chốt
- [x] Tự review: không placeholder · không mâu thuẫn · scope vừa 1 plan · không câu mơ hồ

## Progress log
### 2026-11-29 — Phase 1 và 2 (chờ review)
- Commit: chưa commit
- BE: `ParentMenuIntegrationTest` 16/16 (thêm 2 test), `OpenApiSnapshotTest` 4/4, `ArchitectureRulesTest` 14/14, `ParentMenuControllerTest` 5/5, `KitchenRecordsIntegrationTest` 19/19, `WeeklyCommentIntegrationTest` 25/25. Chưa chạy toàn bộ suite. `spotless:check` fail ở file của thay đổi nhiều ảnh và số liệu tuần.
- App: `node scripts/verify.mjs` → `VERIFY PASS full | format ok | design ok | analyze ok | tests 676 fail 0 skip 0`
- Khác plan: làm liền 2 phase theo yêu cầu user; test BE đặt trong `ParentMenuIntegrationTest` (đã có test thực đơn lớp); thêm `parseDays` trong `live_weekly_menu_source.dart` để dùng chung; không cần sửa `fake_weekly_menu_source.dart`.
- Tiếp: kiểm trên điện thoại; mã Jira; chép phần BE sang plan BE.

### 2026-11-30 — Khôi phục API ảnh ở BE local
- App đã có phần đọc nhiều ảnh. BE local thiếu `meals[].photos` và endpoint tải nên màn hiện “Chưa có ảnh bữa ăn”.
- BE bổ sung danh sách ảnh theo ngày, bữa và điểm trường, đồng thời kiểm tra phân công lớp khi tải ảnh.
- `ParentMenuIntegrationTest` 14/14, kiểm cả bữa có ảnh nhưng chưa có món, ảnh cơ sở khác và tuần chưa công bố. Test App liên quan 34/34. Verify toàn App dừng ở lỗi định dạng có sẵn ngoài phần thực đơn.
