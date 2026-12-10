# Verification — bằng chứng trước khi báo xong (APP)

## Iron Law
Không nói "xong / pass / đã sửa" khi chưa có **output lệnh chạy trong lượt này, sau lần sửa cuối**. Suy luận, kết quả lượt trước không phải bằng chứng. **Skip hoặc chưa chạy = chưa kiểm chứng** — báo đúng (`Verify: chưa chạy — <lý do>`).

Lệnh chuẩn: `node scripts/verify.mjs`. Repo Flutter (có `pubspec.yaml`): kiểm format Dart, `flutter analyze`, `flutter test`; repo Node (có `package.json`): `npm run verify`; chưa có code ⇒ `VERIFY SKIP`. Output tóm tắt, log ở `verify.log`.

## Bằng chứng
| Claim | Bằng chứng |
| --- | --- |
| Xong (khi có code) | Dòng `VERIFY PASS …` trong lượt |
| Bug đã sửa | Output test **fail trước fix** + **pass sau fix** (chưa có test runner ⇒ bước kiểm tay ghi rõ, emulator/máy thật) |
| Khớp contract BE | Đối chiếu `BE:docs/api/openapi.yaml` (snapshot BE khóa bằng test) + source DTO BE, dẫn `file:line` |
| Chạy trên emulator/máy thật | Bước + kết quả `x/y`, môi trường (BE thật hay mock) |
| AI layer nhất quán | `node scripts/check-ai-layer.mjs` exit 0 |
| Không dính file rác | `node scripts/ai-layer/junk-files.mjs` exit 0 (verify tự chạy; cảnh báo `[JUNK] WARN` ⇒ commit hoặc thêm `.gitignore`) |

## 2026-11-29 — Form đăng nhập Mobile qua gateway (đang review)
- Môi trường: `CareNest_APP-video` detached worktree; Flutter 3.47.6 / Dart 3.13.5 gọi bằng đường dẫn tuyệt đối.
- `flutter analyze --no-pub` → No issues found; `dart format --output=none --set-exit-if-changed lib test` → 327 file, 0 đổi; `node scripts/check-design.mjs` → ok.
- `flutter test --no-pub` → 514 pass, 0 fail sau bước hardening cuối của gateway parser/form; `flutter analyze --no-pub` → No issues found sau bước đó.
- `flutter build apk --debug --no-pub --dart-define=CARENEST_API_BASE_URL=https://example.invalid/api` → build thành công `build/app/outputs/flutter-apk/app-debug.apk` (URL giả, chỉ kiểm đóng gói).
- `node scripts/check-ai-layer.mjs` → 0 lỗi, 3 cảnh báo có sẵn ở tài liệu/glob khác.
- `node scripts/verify.mjs` chưa có dòng VERIFY PASS: script kẹt ở bước gọi `dart` qua `cmd` trên Windows, log trống; đã dừng và chạy từng bước tương đương bằng SDK 3.47.6.
- BE: test service/controller và OpenAPI snapshot đạt; Keycloak extension E2E 29/29 bằng Docker project cô lập. App chưa chạy cùng BE/Keycloak thật.
- Chưa kiểm: chạy trên Android/emulator (ADB không có thiết bị/AVD), lưu phiên sau khởi động lại trên thiết bị, đăng nhập ba role với BE thật.

## Báo cáo cuối task
```text
Làn S (≤3 dòng):  Đã làm: … · Verify: <dòng VERIFY | chưa chạy — lý do> · Memory: <chỉ khi có trigger>
Làn M (≤8 dòng):  Đã làm · Rule/AC · Verify · Chưa kiểm chứng (emulator/máy thật, BE thật) · Chờ BE · Memory
Làn L:            ghi đủ vào Progress log của plan; chat chỉ tóm tắt + link plan
```


## 2026-10-08 — Đồng bộ Flutter SDK và lockfile
- Làn L; user duyệt cập nhật lockfile trên dev.
- Môi trường kiểm tra: Windows 11, Flutter 3.47.6 / Dart 3.13.5, PATH của tiến trình chọn D:\Flutter_Setup\stable-3.47.6\flutter\bin.
- Dependency đã đổi đúng 5 package: intl 0.20.3, matcher 0.12.20, meta 1.19.0, test_api 0.7.12, vector_math 2.4.3. pubspec.yaml, lib/ và test/ không đổi.
- Flutter tự bổ sung analyzer.exclude cho thư mục build và nền tảng sinh tự động.
- Trước sửa: VERIFY FAIL full | format ok | analyze FAIL | tests - | 7s | log verify.log. SDK mới với lockfile cũ: enforce-lockfile exit 65.
- Sau sửa: node scripts/verify.mjs → VERIFY PASS full | format ok | analyze ok | tests 27 fail 0 skip 0 | 47s | log verify.log.
- flutter pub get --enforce-lockfile → exit 0, lockfile giữ nguyên; git diff --check → exit 0.
- node scripts/check-ai-layer.mjs → exit 0: 0 lỗi, 4 cảnh báo E7 về glob data/offline/controllers/providers chưa có file.
- Chưa kiểm chứng: build Android/iOS, emulator/máy thật, API BE, cấu hình SDK trong IDE và PATH mặc định. Android còn license chưa chấp nhận.
- Plan: docs/plans/completed/2026-10-08-flutter-sdk-3-47-6.md.
## 2026-11-16 — Phase 1 nền App: đăng nhập PKCE, API client (plan `docs/plans/active/2026-11-16-app-be-integration.md`)
- Môi trường: Windows 11, Flutter 3.47.6 / Dart 3.13.5 qua PATH tiến trình (`D:\Flutter_Setup\stable-3.47.6\flutter\bin`); BE `dev` `f76e9092` chạy local (`run-be-dev.ps1`, DB local có seed), Keycloak + Postgres docker compose `carenest_be-devdb`.
- `flutter pub get --enforce-lockfile` → exit 0.
- `node scripts/verify.mjs` → `VERIFY PASS full | format ok | design ok | analyze ok | tests 338 fail 0 skip 0`.
- `flutter build apk --debug --dart-define-from-file=env/local.example.json` → `√ Built build\app\outputs\flutter-apk\app-debug.apk`.
- Kiểm contract BE + Keycloak bằng script Node trên PC (mô phỏng luồng AppAuth: mở trang đăng nhập Keycloak, gửi form, bắt redirect `carenest://oauth/callback`, đổi code + `code_verifier`; script để ngoài repo, không in token) → 30/30 PASS:
  - Discovery: `issuer` = `http://localhost:8180/realms/carenest`; `end_session_endpoint` = `{issuer}/protocol/openid-connect/logout`; redirect sai bị từ chối (400).
  - GV `0343484905`, bếp `kitchen`, phụ huynh `0335474254`: đăng nhập PKCE được; token `azp` = `carenest-mobile`, `aud` có `carenest-api`, access 300 s, refresh 1800 s (phiên thường); `/accounts/me` 200 đúng role (phụ huynh `childIds` = 2).
  - Hiệu trưởng `principal` với token App: `/accounts/me` → 403 `errorCode` 1101 (App hiện "dùng trên Web").
  - Refresh → token mới, refresh token đổi mới mỗi lần. Logout POST `client_id` + `refresh_token` → 204; refresh token đó sau logout → 400 `invalid_grant`.
  - `GET /accounts/me` không token → 401 `errorCode` 1002; `POST /parent-activation` mã sai → 400 `errorCode` 1006; refresh token rác → 400 `invalid_grant`.
- Chưa kiểm (máy dev không chạy nổi emulator — user 16/11 chọn kiểm contract): App thật trên thiết bị (AppAuth mở Custom Tabs và nhận redirect vào App, `flutter_secure_storage` trên Android, các màn Đăng nhập/Kích hoạt/Tài khoản), tài khoản GV kiêm phụ huynh (seed local không có), khóa tài khoản rồi quay lại App, iOS. Chạy trên điện thoại Android thật (USB + `adb reverse tcp:8080 tcp:8080`, `tcp:8180 tcp:8180`) trước khi merge.

## 2026-11-16 — Sửa 3 Minor sau review: đăng nhập 2 lần, xóa con đang chọn, script kiểm contract
- Môi trường như mục trên (Flutter 3.47.6, BE `dev` `f76e9092` + Keycloak local).
- Test RED trước khi sửa: `signIn_whileLoginPageOpen_opensItOnce` (Expected 1, Actual 2 lượt AppAuth), `activate_whileLoginPageOpen_signInButtonBusy` (nút gọi đăng nhập lần 2), `realMode_sessionExpired_clearsSelectedChild` (Expected `child-1`, Actual `child-2`).
- `node scripts/verify.mjs` → `VERIFY PASS full | format ok | design ok | analyze ok | tests 356 fail 0 skip 0`.
- `node scripts/check-ai-layer.mjs` → 0 lỗi, 1 cảnh báo E7 có sẵn (`lib/**/offline/**/*.dart` chưa có file).
- `node --test scripts/__tests__/*.test.mjs` → 61 pass, 0 fail.
- `node scripts/check-auth-contract.mjs` (script nay trong repo): mật khẩu seed đúng → 30/30 PASS, exit 0; thiếu `CARENEST_SEED_PASSWORD` → exit 2; realm sai → FAIL discovery, exit 1; mật khẩu sai → 4 FAIL đăng nhập, exit 1.
- Chưa kiểm: như mục trên (chạy trên điện thoại Android thật trước khi merge).

## 2026-11-25 — Nối API phụ huynh (plan `docs/plans/active/2026-11-25-parent-api-integration.md`)
- Môi trường: Windows 11, Flutter 3.47.6 qua PATH tiến trình; BE `origin/dev` `a58857f2` chạy local (`run-be-app-dev.ps1`, worktree `be-app-dev`, DB `carenest_appdev`), Keycloak docker `carenest_be-devdb-keycloak-1` :8180.
- `node scripts/verify.mjs` sau từng phần (P0–P6) → PASS; lần P6: `VERIFY PASS full | format ok | design ok | analyze ok | tests 435 fail 0 skip 0`.
- `CARENEST_SEED_PASSWORD=<seed local> node scripts/check-parent-api.mjs --sources` (phụ huynh 2 con `0335474254`) → tất cả PASS:
  - 200 đúng hình dạng: `/accounts/me`, `/children/{id}/profile`, `/attendance/today`, `/me/notifications`, `/attendance?from&to` (từ ngày 1 tới hôm nay), `/daily-health/parent`, `/leave-requests/me`, `/daily-assessments` (8 tuần), `/weekly-comments`, `/evaluations`, `/rewards` (8 tuần), `/health/published`.
  - `POST /leave-requests/preview` cho hôm nay → 400 `errorCode` 4021 (đã quá giờ xin nghỉ hôm nay; App hiện câu BE trả).
  - Con không thuộc tài khoản → 403 `errorCode` 4108; khoảng > 62 ngày → 400 `errorCode` 4109.
  - `--sources`: chạy `tool/parent_sources_live_check.dart` — 5 `Live…Source` (Bé của tôi, Xin nghỉ, Đánh giá, Khen thưởng, Sổ sức khỏe) đọc dữ liệu BE thật không lỗi (chỉ in số đếm).
- `CARENEST_SEED_PASSWORD=<seed local> node scripts/check-auth-contract.mjs` sau khi tách `scripts/lib/oidc-pkce.mjs` → tất cả PASS.
- `docs/integration/BE_API_INDEX.md` sinh lại từ `../be-app-dev` (430 endpoint).
- Chưa kiểm: App thật trên thiết bị (emulator máy dev không khởi động được), thực đơn tuần / hoạt động trong ngày (BE chưa có API, App hiện "Sắp có"), tháng đầu năm học với BE thật (đường thu hẹp khoảng ngày khi BE trả 4109 chỉ có unit test).

## 2026-11-25 — Sửa sau review toàn nhánh (nối API phụ huynh)
- Review độc lập: 6 Important, 12 Minor. Sửa 6 Important, mỗi lỗi có test RED trước: danh sách con tải lại sau mỗi lần đăng nhập; MT chưa đánh giá không vào "Chưa đạt"; tuần thuộc tháng chứa thứ Sáu (OBS-10); khoảng xem lại lùi tới ngày 1 tháng trước; ngoài năm học (hè, BE 4109 mọi khoảng) hiện rỗng thay vì lỗi; màn đọc dữ liệu hiện câu BE khi 403/404/400.
- `node scripts/verify.mjs` → `VERIFY PASS full | format ok | design ok | analyze ok | tests 449 fail 0 skip 0`.
- `CARENEST_SEED_PASSWORD=<seed local> node scripts/check-parent-api.mjs --sources` → tất cả PASS (Đánh giá, Khen thưởng tải từ 01/10; Khen thưởng có 2 tháng).
- Chưa kiểm: như mục trên; tháng hè với BE thật (chỉ unit test).

## 2026-11-29 — PWA dev cho iPhone

- Worktree `CareNest_APP-pwa-dev` từ `origin/dev` `83bc330`; Flutter 3.47.6 / Dart 3.13.5. Checkout APP gốc và `preview/` giữ nguyên.
- Test mới được chạy đỏ trước sửa: PKCE/callback, HTTP chung, callback phục hồi phiên và từ chối vai trò. Test web + native liên quan đều xanh.
- `node scripts/verify.mjs` với PATH Flutter 3.47.6 → `VERIFY PASS full | format ok | design ok | analyze ok | tests 662 fail 0 skip 0`. Lần đầu với Flutter mặc định Dart 3.11.5 thất bại ở pubspec SDK `^3.12.0`; không phải lỗi source.
- `flutter pub get --enforce-lockfile`, `flutter build web --release` với API/auth dev và `flutter build apk --debug` đều exit 0. `docker compose -f compose.dev.yaml config --quiet`, `bash -n deploy/remote-deploy.sh`, YAML parse và `node scripts/check-ai-layer.mjs` (0 lỗi, 4 cảnh báo có sẵn) đạt.
- Chrome headless trên localhost tải trang Đăng nhập và logo CareNest; manifest, favicon và icon PWA trả 200. Đây là kiểm browser desktop, chưa phải Safari iPhone.
- Chưa kiểm: Keycloak client trên realm dev đang chạy, đăng nhập 3 vai trò qua PWA thật, refresh sau khi đóng/mở iPhone, chụp ảnh bữa ăn Safari, DNS và deploy domain. `app-dev.carenest.edu.vn` NXDOMAIN; GitHub environment `dev` của repo APP chưa có secret VPS.
