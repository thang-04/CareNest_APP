---
id: APP-ENV-261220-pwa-stale-bundle
type: env
roles: [parent, teacher, kitchen]
screens: [all]
platforms: [both]
be_refs: []
status: fixed
date: 2026-12-20
keywords: [PWA, deploy, cache, main.dart.js, Cache-Control, Ctrl+Shift+R]
similar_to: []
---

# APP-ENV-261220-pwa-stale-bundle — PWA chạy bản cũ sau khi deploy

## Symptom
`deploy-revision.txt` trên `app-dev.carenest.edu.vn` đã là commit mới, nhưng App vẫn thiếu phần vừa sửa.

## Root cause
`deploy/nginx.conf` không gửi `Cache-Control` cho `main.dart.js`. Tên file không đổi giữa các bản, nên trình duyệt tự ước lượng thời hạn và dùng lại bản cũ.

## Fix
Thêm `Cache-Control: no-cache` cho `location /`. Trình duyệt hỏi lại server mỗi lần mở, nhận 304 khi file chưa đổi. Trình duyệt đang giữ bản cũ cần tải lại bằng Ctrl+Shift+R một lần.

## Regression test
`app code is revalidated on every load` tại `scripts/__tests__/pwa-deploy-network.test.mjs`.
