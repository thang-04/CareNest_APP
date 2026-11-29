# Deploy PWA dev

`app-dev.carenest.edu.vn` chỉ dùng dữ liệu từ BE dev. Production không nằm trong workflow này.

## Điều kiện trước khi chạy

1. Tạo bản ghi DNS `app-dev.carenest.edu.vn` trỏ cùng VPS với `dev.carenest.edu.vn`. Kiểm `Resolve-DnsName app-dev.carenest.edu.vn -Type A` có địa chỉ trước khi bật workflow.
2. Repo GitHub `CareNest_APP` cần environment `dev` và bốn secret `VPS_HOST`, `VPS_PORT`, `VPS_USER`, `VPS_SSH_KEY`. Dùng giá trị VPS đang dùng ở workflow FE/BE; không chép secret vào repo hoặc log.
3. BE dev cần chạy source có `CARENEST_MOBILE_CLIENT_IDS=carenest-mobile,carenest-pwa`. Realm dev đã tồn tại sẽ **không** nhận client mới qua `--import-realm`; quản trị viên chạy `CareNest_BE/docker/keycloak/auth/sync-pwa-client.mjs` qua tunnel Keycloak dev: trước tiên không tham số để xem preview, rồi mới `--apply`. Script chỉ tạo `carenest-pwa`; client khác không bị sửa. Biến cần đặt trong shell: `KEYCLOAK_URL=http://localhost:18322`, `KC_BOOTSTRAP_ADMIN_USERNAME`, `KC_BOOTSTRAP_ADMIN_PASSWORD`. Tunnel tới cổng `127.0.0.1:18322` trên VPS. Sau khi tạo, xác nhận redirect và Web Origins đều đúng `https://app-dev.carenest.edu.vn`.
4. Trên VPS, Caddy phải import `/data/thangnd/CAPSTONE/caddy/*.caddy`, quyền `sudo -n systemctl reload caddy` và cổng loopback `18302` còn trống. BE dev dùng `18311` cho API.

## Workflow

Pull request vào `dev` chạy analyze, test và build web. Push `dev` chỉ sau khi các điều kiện trên đạt: workflow upload `build/web`, chạy nginx Docker ở `127.0.0.1:18302`, thêm site Caddy `app-dev.caddy` và smoke đúng SHA bản build qua loopback lẫn HTTPS. Nếu bước deploy lỗi, script đưa site và cấu hình trước đó trở lại rồi reload Caddy. Không động vào container FE/BE, DB hoặc tài khoản demo.

## Kiểm trên iPhone

Safari mở `https://app-dev.carenest.edu.vn` → Chia sẻ → Thêm vào Màn hình chính. Mở từ icon CareNest; kiểm đăng nhập Keycloak và một màn dữ liệu thật với từng vai trò phụ huynh, giáo viên, bếp; đóng/mở lại để kiểm refresh token; đăng xuất rồi mở lại; thử chụp ảnh bữa ăn trên Safari. Build web hoặc smoke HTTP không thay thế được các bước này.
