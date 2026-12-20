import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';

typedef ForegroundPush = ({
  int id,
  String? messageId,
  String? title,
  String? body,
});

abstract interface class PushProvider {
  Future<void> initialize();
  Future<bool> requestPermission();
  Future<String?> token();
  Future<int?> initialNotification();
  Stream<String> get tokenChanges;
  Stream<int> get opened;
  Stream<ForegroundPush> get foreground;
  Future<void> showBanner(ForegroundPush push);
}

enum PushIssue {
  unavailable,
  permissionDenied,
  tokenUnavailable,
  registrationFailed,
}

class FirebasePushProvider implements PushProvider {
  static const _channel = MethodChannel('carenest/push');
  int? _id(RemoteMessage message) =>
      int.tryParse(message.data['notificationId']?.toString() ?? '');
  Stream<int> _ids(Stream<RemoteMessage> messages) =>
      messages.map(_id).where((id) => id != null && id > 0).cast<int>();
  @override
  Future<void> initialize() async {
    await Firebase.initializeApp();
  }

  @override
  Future<bool> requestPermission() async =>
      (await FirebaseMessaging.instance.requestPermission())
          .authorizationStatus !=
      AuthorizationStatus.denied;
  @override
  Future<String?> token() => FirebaseMessaging.instance.getToken();
  @override
  Future<int?> initialNotification() async {
    final message = await FirebaseMessaging.instance.getInitialMessage();
    return message == null ? null : _id(message);
  }

  @override
  Stream<String> get tokenChanges => FirebaseMessaging.instance.onTokenRefresh;
  @override
  Stream<int> get opened => _ids(FirebaseMessaging.onMessageOpenedApp);
  @override
  Stream<ForegroundPush> get foreground => FirebaseMessaging.onMessage
      .where((message) => (_id(message) ?? 0) > 0)
      .map(
        (message) => (
          id: _id(message)!,
          messageId: message.messageId,
          title: message.notification?.title,
          body: message.notification?.body,
        ),
      );

  // Android không tự vẽ thanh thông báo khi App đang mở
  @override
  Future<void> showBanner(ForegroundPush push) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    await _channel.invokeMethod<void>('showBanner', {
      'id': push.id,
      'messageId': push.messageId,
      'title': push.title,
      'body': push.body,
    });
  }
}

class PushCoordinator {
  PushCoordinator(
    this.session,
    this.api,
    this.onOpen, {
    this.onForeground,
    this.onIssue,
    FlutterSecureStorage? storage,
    PushProvider? provider,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _provider = provider ?? FirebasePushProvider();
  final MobileSession session;
  final MobileApi api;
  final void Function(int notificationId) onOpen;
  final void Function(int notificationId)? onForeground;
  final void Function(PushIssue issue)? onIssue;
  final FlutterSecureStorage _storage;
  final PushProvider _provider;
  bool _ready = false;
  StreamSubscription<String>? _tokens;
  StreamSubscription<int>? _opens;
  StreamSubscription<ForegroundPush>? _foreground;
  String? _registeredToken;
  int? _owner;
  int? _ownerGeneration;
  int? _pendingId;
  final Set<String> _processing = {};
  final Set<PushIssue> _reportedIssues = {};
  Future<void> _operations = Future.value();

  void _report(PushIssue issue, [Object? error]) {
    if (!_reportedIssues.add(issue)) return;
    if (kDebugMode) {
      debugPrint(
        'CareNest push: ${issue.name}${error == null ? '' : ' ($error)'}',
      );
    }
    onIssue?.call(issue);
  }

  Future<bool> initialize() async {
    try {
      await _provider.initialize();
      _ready = true;
      _opens = _provider.opened.listen(open);
      _foreground = _provider.foreground.listen((push) {
        // Chưa đăng nhập: hiện như khi App chạy nền; chạm vào thì chờ đăng nhập rồi mở
        unawaited(
          session.signedIn ? _showForeground(push.id) : _showBanner(push),
        );
      });
      final initial = await _provider.initialNotification();
      if (initial != null && initial > 0) open(initial);
      return true;
    } catch (error) {
      _report(PushIssue.unavailable, error);
      return false;
    }
  }

  void open(int id) {
    if (id <= 0) return;
    _pendingId = id;
    unawaited(_openPending());
  }

  Future<void> _showBanner(ForegroundPush push) async {
    try {
      await _provider.showBanner(push);
    } catch (error) {
      if (kDebugMode) debugPrint('CareNest push: banner lỗi ($error)');
    }
  }

  Future<void> receiveForeground(int id) => _showForeground(id);

  Future<void> _showForeground(int id) async {
    final owner = session.userId;
    if (owner == null) return;
    final key = 'push.display.$owner.$id';
    if (!_processing.add(key)) return;
    try {
      if (await _storage.read(key: key) == '1' || session.userId != owner) {
        return;
      }
      await _storage.write(key: key, value: '1');
      if (session.userId == owner) onForeground?.call(id);
    } finally {
      _processing.remove(key);
    }
  }

  Future<void> _openPending() async {
    final id = _pendingId;
    final owner = session.userId;
    if (id == null || owner == null) return;
    final key = 'push.open.$owner.$id';
    if (!_processing.add(key)) return;
    try {
      if (await _storage.read(key: key) == '1') {
        _pendingId = null;
        return;
      }
      if (session.userId != owner || _pendingId != id) return;
      await _storage.write(key: key, value: '1');
      if (session.userId != owner || _pendingId != id) return;
      _pendingId = null;
      onOpen(id);
    } finally {
      _processing.remove(key);
    }
  }

  Future<void> startSession() async {
    final owner = session.userId;
    if (!_ready || owner == null) {
      await _openPending();
      return;
    }
    await _tokens?.cancel();
    _owner = owner;
    _ownerGeneration = session.generation;
    try {
      final permission = await _provider.requestPermission();
      final token = await _provider.token();
      if (!permission) {
        // Thiết bị có thể đã đăng ký từ lần trước: giữ token để logout còn gỡ.
        _registeredToken = token;
        _report(PushIssue.permissionDenied);
      } else if (token == null || token.isEmpty) {
        _report(PushIssue.tokenUnavailable);
      } else {
        _tokens = _provider.tokenChanges.listen(
          (value) =>
              unawaited(_enqueueRegister(owner, value).catchError((_) {})),
        );
        await _enqueueRegister(owner, token);
      }
    } finally {
      await _openPending();
    }
  }

  Future<void> _enqueueRegister(int owner, String token) {
    _operations = _operations.catchError((_) {}).then((_) async {
      if (_owner != owner ||
          session.userId != owner ||
          session.generation != _ownerGeneration) {
        return;
      }
      final previous = _registeredToken;
      if (previous != null && previous != token) {
        try {
          await api.unregisterDevice(previous);
        } catch (_) {
          /* Token cũ sẽ hết hiệu lực ở FCM. */
        }
      }
      _registeredToken = token;
      try {
        await api.registerDevice(token);
      } catch (error) {
        _report(PushIssue.registrationFailed, error);
        rethrow;
      }
    });
    return _operations;
  }

  Future<bool> stopSession() async {
    await _tokens?.cancel();
    _tokens = null;
    await _operations.catchError((_) {});
    final token = _registeredToken;
    var removed = true;
    if (token != null &&
        _owner == session.userId &&
        _ownerGeneration == session.generation) {
      try {
        await api.unregisterDevice(token);
      } catch (_) {
        removed = false;
      }
    }
    _owner = null;
    _ownerGeneration = null;
    _registeredToken = null;
    return removed;
  }

  Future<void> dispose() async {
    await _tokens?.cancel();
    await _opens?.cancel();
    await _foreground?.cancel();
  }
}
