import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:carenest_app/features/shared/notifications/data/push_coordinator.dart';
import 'package:carenest_app/features/shared/notifications/domain/push_access.dart';

class FakeSession extends MobileSession {
  int? owner;
  @override
  int? get userId => owner;
  @override
  bool get signedIn => owner != null;
}

class FakeProvider implements PushProvider {
  final tokenController = StreamController<String>.broadcast(sync: true);
  final openController = StreamController<int>.broadcast(sync: true);
  final foregroundController = StreamController<ForegroundPush>.broadcast(
    sync: true,
  );
  final banners = <ForegroundPush>[];
  bool failBanner = false;
  bool allowed = true;
  bool failInitialize = false;
  String? currentToken = 'fake-token-a';
  bool failToken = false;
  int asked = 0;
  @override
  bool asksOnTap = false;
  PushAccess browserAccess = PushAccess.askable;
  @override
  PushAccess access() => browserAccess;
  @override
  Future<void> initialize() async {
    if (failInitialize) throw StateError('missing firebase config');
  }

  @override
  Future<bool> requestPermission() async {
    asked++;
    if (asksOnTap) {
      browserAccess = allowed ? PushAccess.granted : PushAccess.blocked;
    }
    return allowed;
  }

  @override
  Future<String?> token() async {
    if (failToken) throw StateError('push service unavailable');
    return currentToken;
  }

  @override
  Future<int?> initialNotification() async => null;
  @override
  Stream<String> get tokenChanges => tokenController.stream;
  @override
  Stream<int> get opened => openController.stream;
  @override
  Stream<ForegroundPush> get foreground => foregroundController.stream;
  @override
  Future<void> showBanner(ForegroundPush push) async {
    if (failBanner) throw PlatformException(code: 'SHOW_FAILED');
    banners.add(push);
  }

  Future<void> close() async {
    await tokenController.close();
    await openController.close();
    await foregroundController.close();
  }
}

class FakeApi extends MobileApi {
  FakeApi(super.session);
  final calls = <String>[];
  bool offline = false;
  @override
  Future<void> registerDevice(String token) async {
    calls.add('register:${session.userId}:$token');
    if (offline) throw Exception('offline');
  }

  @override
  Future<void> unregisterDevice(String token) async {
    calls.add('unregister:${session.userId}:$token');
    if (offline) throw Exception('offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets(
    'giữ ID qua đăng nhập và dedup theo tài khoản, kể cả tạo coordinator mới',
    (tester) async {
      final session = FakeSession();
      final opened = <int>[];
      final coordinator = PushCoordinator(
        session,
        MobileApi(session),
        opened.add,
      );
      coordinator.open(42);
      await tester.pump();
      expect(opened, isEmpty);
      session.owner = 1;
      await coordinator.startSession();
      expect(opened, [42]);
      coordinator.open(42);
      await tester.pumpAndSettle();
      expect(opened, [42]);
      final restarted = PushCoordinator(
        session,
        MobileApi(session),
        opened.add,
      );
      restarted.open(42);
      await tester.pumpAndSettle();
      expect(opened, [42]);
      session.owner = 2;
      restarted.open(42);
      await tester.pumpAndSettle();
      expect(opened, [42, 42]);
      await coordinator.dispose();
      await restarted.dispose();
    },
  );

  test(
    'không hiển thị lặp trong App cho cùng userId và notificationId',
    () async {
      final session = FakeSession()..owner = 1;
      final displayed = <int>[];
      final coordinator = PushCoordinator(
        session,
        MobileApi(session),
        (_) {},
        onForeground: displayed.add,
      );
      await coordinator.receiveForeground(12);
      await coordinator.receiveForeground(12);
      session.owner = 2;
      await coordinator.receiveForeground(12);
      expect(displayed, [12, 12]);
      await coordinator.dispose();
    },
  );

  test(
    'App đang mở: chưa đăng nhập hiện thanh thông báo, đã đăng nhập báo trong App',
    () async {
      const push = (id: 7, messageId: 'm7', title: 'Tiêu đề', body: 'Nội dung');
      final session = FakeSession();
      final provider = FakeProvider();
      final inApp = <int>[];
      final opened = <int>[];
      final coordinator = PushCoordinator(
        session,
        FakeApi(session),
        opened.add,
        onForeground: inApp.add,
        provider: provider,
      );
      await coordinator.initialize();
      provider.foregroundController.add(push);
      await pumpEventQueue();
      expect(provider.banners, [push]);
      expect(inApp, isEmpty);

      provider.openController.add(push.id);
      await pumpEventQueue();
      expect(opened, isEmpty);
      session.owner = 1;
      await coordinator.startSession();
      expect(opened, [push.id]);

      provider.foregroundController.add((
        id: 8,
        messageId: 'm8',
        title: null,
        body: null,
      ));
      await pumpEventQueue();
      expect(provider.banners, [push]);
      expect(inApp, [8]);
      await coordinator.dispose();
      await provider.close();
    },
  );

  test('máy không vẽ được thanh thông báo thì App vẫn chạy', () async {
    final session = FakeSession();
    final provider = FakeProvider()..failBanner = true;
    final coordinator = PushCoordinator(
      session,
      FakeApi(session),
      (_) {},
      provider: provider,
    );
    await coordinator.initialize();
    provider.foregroundController.add((
      id: 7,
      messageId: null,
      title: null,
      body: null,
    ));
    await pumpEventQueue();
    expect(provider.banners, isEmpty);
    await coordinator.dispose();
    await provider.close();
  });

  test('đăng ký, đổi token, logout và tài khoản mới dùng đúng phiên', () async {
    final session = FakeSession()..owner = 1;
    final provider = FakeProvider();
    final api = FakeApi(session);
    final coordinator = PushCoordinator(
      session,
      api,
      (_) {},
      provider: provider,
    );
    expect(await coordinator.initialize(), isTrue);
    await coordinator.startSession();
    provider.tokenController.add('fake-token-b');
    await Future<void>.delayed(Duration.zero);
    expect(await coordinator.stopSession(), isTrue);
    session.owner = 2;
    provider.currentToken = 'fake-token-b';
    await coordinator.startSession();
    expect(api.calls, [
      'register:1:fake-token-a',
      'unregister:1:fake-token-a',
      'register:1:fake-token-b',
      'unregister:1:fake-token-b',
      'register:2:fake-token-b',
    ]);
    await coordinator.dispose();
    await provider.close();
  });

  test(
    'logout ngoại tuyến báo chưa hủy token và không nhận đăng ký tiếp',
    () async {
      final session = FakeSession()..owner = 1;
      final provider = FakeProvider();
      final api = FakeApi(session);
      final coordinator = PushCoordinator(
        session,
        api,
        (_) {},
        provider: provider,
      );
      await coordinator.initialize();
      await coordinator.startSession();
      api.offline = true;
      expect(await coordinator.stopSession(), isFalse);
      provider.tokenController.add('fake-token-new');
      await Future<void>.delayed(Duration.zero);
      expect(api.calls, [
        'register:1:fake-token-a',
        'unregister:1:fake-token-a',
      ]);
      await coordinator.dispose();
      await provider.close();
    },
  );

  test(
    'từ chối quyền không đăng ký token nhưng vẫn xử lý đích đang chờ',
    () async {
      final session = FakeSession()..owner = 1;
      final provider = FakeProvider()..allowed = false;
      final api = FakeApi(session);
      final opened = <int>[];
      final issues = <PushIssue>[];
      final coordinator = PushCoordinator(
        session,
        api,
        opened.add,
        provider: provider,
        onIssue: issues.add,
      );
      await coordinator.initialize();
      provider.openController.add(91);
      await coordinator.startSession();
      await Future<void>.delayed(Duration.zero);
      expect(opened, [91]);
      expect(api.calls, isEmpty);
      expect(await coordinator.stopSession(), isTrue);
      expect(api.calls, ['unregister:1:fake-token-a']);
      expect(issues, [PushIssue.permissionDenied]);
      await coordinator.dispose();
      await provider.close();
    },
  );

  test('thiếu cấu hình Firebase báo rõ và không làm App crash', () async {
    final session = FakeSession();
    final provider = FakeProvider()..failInitialize = true;
    final issues = <PushIssue>[];
    final coordinator = PushCoordinator(
      session,
      MobileApi(session),
      (_) {},
      provider: provider,
      onIssue: issues.add,
    );
    expect(await coordinator.initialize(), isFalse);
    expect(issues, [PushIssue.unavailable]);
    await coordinator.dispose();
    await provider.close();
  });

  test(
    'lỗi đăng ký thiết bị được báo nhưng danh sách App không bị chặn',
    () async {
      final session = FakeSession()..owner = 1;
      final provider = FakeProvider();
      final api = FakeApi(session)..offline = true;
      final issues = <PushIssue>[];
      final coordinator = PushCoordinator(
        session,
        api,
        (_) {},
        provider: provider,
        onIssue: issues.add,
      );
      await coordinator.initialize();
      await expectLater(coordinator.startSession(), throwsException);
      expect(issues, [PushIssue.registrationFailed]);
      await coordinator.dispose();
      await provider.close();
    },
  );

  group('PWA', () {
    late FakeSession session;
    late FakeProvider provider;
    late FakeApi api;
    late List<PushIssue> issues;
    late List<int> opened;
    late PushCoordinator coordinator;

    setUp(() async {
      session = FakeSession()..owner = 1;
      provider = FakeProvider()..asksOnTap = true;
      api = FakeApi(session);
      issues = [];
      opened = [];
      coordinator = PushCoordinator(
        session,
        api,
        opened.add,
        provider: provider,
        onIssue: issues.add,
      );
      await coordinator.initialize();
    });
    tearDown(() async {
      await coordinator.dispose();
      await provider.close();
    });

    test('đăng nhập chỉ mời, bấm Bật mới xin quyền và đăng ký', () async {
      provider.openController.add(5);
      await coordinator.startSession();
      await pumpEventQueue();
      expect(provider.asked, 0);
      expect(coordinator.optIn.value, PushAccess.askable);
      expect(opened, [5]);
      expect(api.calls, isEmpty);

      expect(await coordinator.enable(), isTrue);
      expect(provider.asked, 1);
      expect(coordinator.optIn.value, isNull);
      expect(api.calls, ['register:1:fake-token-a']);

      expect(await coordinator.stopSession(), isTrue);
      expect(api.calls.last, 'unregister:1:fake-token-a');
    });

    test('đã cho phép từ trước thì đăng ký luôn, không hỏi lại', () async {
      provider.browserAccess = PushAccess.granted;
      await coordinator.startSession();
      expect(provider.asked, 0);
      expect(coordinator.optIn.value, isNull);
      expect(api.calls, ['register:1:fake-token-a']);
    });

    test('từ chối quyền: báo bị chặn, không đăng ký', () async {
      provider.allowed = false;
      await coordinator.startSession();
      expect(await coordinator.enable(), isFalse);
      expect(coordinator.optIn.value, PushAccess.blocked);
      expect(api.calls, isEmpty);
      expect(issues, isEmpty);
    });

    test('iPhone trong tab: hướng dẫn, không báo lỗi', () async {
      provider.browserAccess = PushAccess.needsInstall;
      await coordinator.startSession();
      expect(coordinator.optIn.value, PushAccess.needsInstall);
      expect(issues, isEmpty);
    });

    test('lấy token hoặc đăng ký lỗi thì bấm lại được', () async {
      await coordinator.startSession();
      provider.failToken = true;
      expect(await coordinator.enable(), isFalse);
      expect(coordinator.optIn.value, PushAccess.granted);
      provider.failToken = false;
      api.offline = true;
      expect(await coordinator.enable(), isFalse);
      expect(coordinator.optIn.value, PushAccess.granted);
      api.offline = false;
      expect(await coordinator.enable(), isTrue);
      expect(coordinator.optIn.value, isNull);
    });

    test('đăng xuất thì bỏ lời mời', () async {
      await coordinator.startSession();
      await coordinator.stopSession();
      expect(coordinator.optIn.value, isNull);
    });
  });
}
