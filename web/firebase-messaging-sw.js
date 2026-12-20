// Nhận thông báo đẩy khi PWA đóng hoặc chạy nền.

function notificationId(notification) {
  const id = notification.data?.FCM_MSG?.data?.notificationId;
  return /^[1-9]\d*$/.test(String(id ?? '')) ? Number(id) : null;
}

async function openApp(id) {
  const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
  const client = windows.find((item) => item.visibilityState === 'visible') ?? windows[0];
  if (client) {
    try {
      await client.focus();
      if (id) client.postMessage({ type: 'carenest-open-notification', id });
      return;
    } catch {
      // Cửa sổ cũ không đưa lên được thì mở cửa sổ mới
    }
  }
  await self.clients.openWindow(id ? `/?notification=${id}` : '/');
}

// Phải đăng ký trước Firebase: listener của Firebase chặn các listener sau nó
self.addEventListener('notificationclick', (event) => {
  event.stopImmediatePropagation();
  event.notification.close();
  event.waitUntil(openApp(notificationId(event.notification)));
});

importScripts(
  'https://www.gstatic.com/firebasejs/12.19.0/firebase-app-compat.js',
  'https://www.gstatic.com/firebasejs/12.19.0/firebase-messaging-compat.js',
);

// Định danh công khai, phải trùng lib/features/shared/notifications/data/web_push_config.dart
firebase.initializeApp({
  apiKey: 'AIzaSyBlgjWXgSOCev2AxcAchYFBRBtgFGpyx48', // carenest:allow-secret — khóa web công khai
  appId: '1:238240810959:web:66b9d9fcc9d103f1dcf4ba',
  messagingSenderId: '238240810959',
  projectId: 'carenest-ce9f9',
});
firebase.messaging();
