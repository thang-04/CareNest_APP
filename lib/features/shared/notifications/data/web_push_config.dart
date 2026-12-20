import 'package:firebase_core/firebase_core.dart';

/// Định danh công khai của bản web, phải trùng `web/firebase-messaging-sw.js`.
abstract final class WebPushConfig {
  static const options = FirebaseOptions(
    apiKey:
        'AIzaSyBlgjWXgSOCev2AxcAchYFBRBtgFGpyx48', // carenest:allow-secret — khóa web công khai
    appId: '1:238240810959:web:66b9d9fcc9d103f1dcf4ba',
    messagingSenderId: '238240810959',
    projectId: 'carenest-ce9f9',
    authDomain: 'carenest-ce9f9.firebaseapp.com',
    storageBucket: 'carenest-ce9f9.firebasestorage.app',
  );
  static const vapidKey =
      'BL7MfcwwVH28Qq97hPb1_sHAg3DFi6zcqjLRx6iBYBqmXq46uTETmS5NbNiizoI93NRQ7k3NOXOH2A4XUY6aRvg';
}
