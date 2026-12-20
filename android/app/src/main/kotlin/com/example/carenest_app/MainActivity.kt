package com.example.carenest_app

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import android.os.Bundle

class MainActivity : FlutterActivity() {
    private var pendingBytes: ByteArray? = null
    private var pendingResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createNotificationChannel()
    }

    // IMPORTANCE_HIGH để banner nổi phía trên; channel mặc định của FCM chỉ nằm trong khay
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            getString(R.string.notification_channel_id),
            getString(R.string.notification_channel_name),
            NotificationManager.IMPORTANCE_HIGH,
        )
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }

    // Chạm vào: google.message_id để firebase_messaging nhận như banner FCM do hệ thống vẽ
    private fun showBanner(id: Int, messageId: String?, title: String?, body: String?) {
        val open = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra("google.message_id", messageId)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, getString(R.string.notification_channel_id))
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
                .setPriority(Notification.PRIORITY_HIGH)
                .setDefaults(Notification.DEFAULT_ALL)
        }
        val notification = builder
            .setSmallIcon(R.drawable.ic_notification)
            .setColor(getColor(R.color.notification))
            .setContentTitle(title ?: getString(R.string.notification_channel_name))
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setContentIntent(
                PendingIntent.getActivity(
                    this, id, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            .build()
        getSystemService(NotificationManager::class.java).notify("push", id, notification)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "carenest/push").setMethodCallHandler { call, result ->
            if (call.method != "showBanner") { result.notImplemented(); return@setMethodCallHandler }
            val id = call.argument<Number>("id")?.toInt()
            if (id == null) { result.error("INVALID", "Thiếu id thông báo", null); return@setMethodCallHandler }
            try {
                showBanner(id, call.argument("messageId"), call.argument("title"), call.argument("body"))
                result.success(null)
            } catch (e: Exception) { result.error("SHOW_FAILED", "Không hiện được thông báo", null) }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "carenest/files").setMethodCallHandler { call, result ->
            if (call.method != "save") { result.notImplemented(); return@setMethodCallHandler }
            if (pendingResult != null) { result.error("BUSY", "Đang lưu một tệp khác", null); return@setMethodCallHandler }
            val bytes = call.argument<ByteArray>("bytes")
            val name = call.argument<String>("name")
            if (bytes == null || name == null) { result.error("INVALID", "Thiếu dữ liệu tệp", null); return@setMethodCallHandler }
            pendingBytes = bytes
            pendingResult = result
            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = call.argument<String>("type") ?: "application/octet-stream"
                putExtra(Intent.EXTRA_TITLE, name)
            }
            try { startActivityForResult(intent, 903) } catch (e: Exception) {
                pendingBytes = null; pendingResult = null; result.error("SAVE_FAILED", "Không mở được nơi lưu tệp", null)
            }
        }
    }

    @Deprecated("FlutterActivity still dispatches activity results through this callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 903) return
        val result = pendingResult
        val bytes = pendingBytes
        pendingResult = null; pendingBytes = null
        if (resultCode != Activity.RESULT_OK || data?.data == null || bytes == null) { result?.success(null); return }
        try {
            val stream = contentResolver.openOutputStream(data.data!!) ?: throw IllegalStateException()
            stream.use { it.write(bytes) }
            result?.success(null)
        } catch (e: Exception) { result?.error("SAVE_FAILED", "Không thể lưu tệp", null) }
    }
}
