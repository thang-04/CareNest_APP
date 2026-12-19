import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/features/shared/account/domain/account_profile.dart';
import 'package:carenest_app/features/shared/notifications/data/live_notification_source.dart';
import 'package:carenest_app/features/shared/notifications/presentation/screens/notification_detail_screen.dart';
import 'package:carenest_app/features/shared/notifications/presentation/screens/notifications_screen.dart';
import 'package:carenest_app/features/shared/notifications/presentation/widgets/notification_image.dart';

import '../../../helpers/pump_app.dart';

// Ảnh PNG 1×1 tự tạo, không phải ảnh thật
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

/// `Image.memory` giải mã ngoài đồng hồ giả của widget test.
Future<void> settleImages(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
  }
}

class FakeCredentials implements MobileCredentials {
  @override
  int get generation => 1;
  @override
  int? get userId => 1;
  @override
  Future<String> accessToken({bool force = false}) async => 'fake';
}

class DetailApi extends MobileApi {
  DetailApi() : super(FakeCredentials());
  final calls = <String>[];
  bool forbidden = false;
  bool rejectMarkRead = false;
  bool failBinary = false;
  List<Map<String, Object>> attachments = [
    {'id': 9, 'fileName': 'demo.pdf', 'contentType': 'application/pdf'},
  ];
  @override
  Future<Object?> json(String method, String path, {Object? body}) async {
    calls.add('$method $path');
    if (forbidden) throw ApiFailure(403, 'forbidden');
    if (rejectMarkRead && path == '/me/notifications/77/read') {
      throw ApiFailure(403, 'Invalid CORS request');
    }
    if (path == '/me/notifications?limit=100') {
      return {
        'unreadCount': 1,
        'items': [
          {
            'id': 77,
            'type': 'SCHOOL_ANNOUNCEMENT',
            'typeLabel': 'Thông báo của trường',
            'title': 'Họp phụ huynh',
            'body': 'Tóm tắt',
            'createdAt': '2026-11-18T01:00:00Z',
            'readAt': null,
          },
          {
            'id': 76,
            'type': 'MENU_PUBLISHED',
            'typeLabel': 'Thực đơn',
            'title': 'Thực đơn tuần mới',
            'createdAt': '2026-11-10T01:00:00Z',
            'readAt': '2026-11-10T02:00:00Z',
          },
        ],
      };
    }
    if (path == '/me/notifications/77') {
      return {
        'id': 77,
        'title': 'Bản tóm tắt',
        'body': 'ngắn',
        'typeLabel': 'Thông báo của trường',
        'announcementId': 88,
      };
    }
    if (path == '/me/announcements/88') {
      return {
        'id': 88,
        'title': 'Bản đầy đủ',
        'body': 'D' * 700,
        'senderName': 'Người gửi mẫu',
        'attachments': attachments,
      };
    }
    return {};
  }

  @override
  Future<Uint8List> binary(String path) async {
    calls.add('GET $path');
    if (failBinary) throw ApiFailure(503, 'offline');
    return _pixel;
  }
}

Future<void> pumpDetail(WidgetTester tester, DetailApi api) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: NotificationDetailScreen(
        role: AppRole.parent,
        id: '77',
        source: LiveNotificationSource(api),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('mở A20 rồi A07 để hiện toàn văn và tải tệp A08 có xác thực', (
    tester,
  ) async {
    usePhoneSize(tester);
    final api = DetailApi();
    Map<Object?, Object?>? saved;
    const channel = MethodChannel('carenest/files');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          saved = call.arguments as Map<Object?, Object?>;
          return null;
        });
    await pumpDetail(tester, api);
    expect(find.text('Bản đầy đủ'), findsOneWidget);
    expect(find.text('Thông báo của trường'), findsOneWidget);
    expect(find.text('D' * 700), findsOneWidget);
    expect(find.textContaining('Người gửi mẫu'), findsOneWidget);
    // Toàn văn dài đẩy tệp xuống dưới; ListView chỉ dựng phần đang hiện
    await tester.scrollUntilVisible(find.text('demo.pdf'), 300);
    await tester.ensureVisible(find.text('demo.pdf'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('demo.pdf'));
    await tester.pumpAndSettle();
    expect(saved?['name'], 'demo.pdf');
    expect(api.calls, [
      'GET /me/notifications/77',
      'GET /me/announcements/88',
      'POST /me/notifications/77/read',
      'GET /announcement-attachments/9/content',
    ]);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets(
    'ảnh đính kèm hiện thẳng, chạm xem toàn màn; PDF vẫn là dòng tệp',
    (tester) async {
      usePhoneSize(tester);
      final api = DetailApi()
        ..attachments = [
          {'id': 9, 'fileName': 'demo.pdf', 'contentType': 'application/pdf'},
          {'id': 10, 'fileName': 'demo.png', 'contentType': 'image/png'},
        ];
      await pumpDetail(tester, api);
      final image = find.bySemanticsLabel('Xem ảnh demo.png');
      await tester.scrollUntilVisible(find.byType(NotificationImage), 300);
      await settleImages(tester);
      await tester.ensureVisible(find.byType(NotificationImage));
      await tester.pumpAndSettle();
      expect(image, findsOneWidget);
      expect(find.text('demo.png'), findsNothing);
      expect(find.text('demo.pdf'), findsOneWidget);

      await tester.tap(image);
      await tester.pumpAndSettle();
      expect(find.text('demo.png'), findsOneWidget);
      expect(find.byTooltip('Lưu ảnh về máy'), findsOneWidget);
      expect(
        api.calls.where((c) => c == 'GET /announcement-attachments/10/content'),
        hasLength(1),
      );
      expect(
        api.calls,
        isNot(contains('GET /announcement-attachments/9/content')),
      );
    },
  );

  testWidgets('ảnh lỗi mạng báo rõ và thử lại được', (tester) async {
    usePhoneSize(tester);
    final api = DetailApi()
      ..failBinary = true
      ..attachments = [
        {'id': 10, 'fileName': 'demo.png', 'contentType': 'image/png'},
      ];
    await pumpDetail(tester, api);
    await tester.scrollUntilVisible(find.text('Thử lại'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Chưa tải được ảnh demo.png.'), findsOneWidget);
    api.failBinary = false;
    await tester.tap(find.text('Thử lại'));
    await settleImages(tester);
    expect(find.text('Chưa tải được ảnh demo.png.'), findsNothing);
    expect(find.bySemanticsLabel('Xem ảnh demo.png'), findsOneWidget);
  });

  testWidgets('Vẫn đọc được toàn văn và thử lại khi lưu đã đọc bị từ chối', (
    tester,
  ) async {
    usePhoneSize(tester);
    final api = DetailApi()..rejectMarkRead = true;
    await pumpDetail(tester, api);
    expect(find.text('Bản đầy đủ'), findsOneWidget);
    expect(find.text('Chưa lưu được trạng thái đã đọc.'), findsOneWidget);
    api.rejectMarkRead = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa lưu được trạng thái đã đọc.'), findsNothing);
    expect(
      api.calls.where((c) => c == 'POST /me/notifications/77/read'),
      hasLength(2),
    );
  });

  testWidgets('403 hiển thị an toàn và không gọi nội dung tin trường', (
    tester,
  ) async {
    usePhoneSize(tester);
    final api = DetailApi()..forbidden = true;
    await pumpDetail(tester, api);
    expect(find.text('Không tìm thấy thông báo'), findsOneWidget);
    expect(api.calls, ['GET /me/notifications/77']);
  });

  testWidgets(
    'danh sách thật: nhóm theo ngày, nhãn loại, đánh dấu đã đọc gọi BE',
    (tester) async {
      usePhoneSize(tester);
      final api = DetailApi();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildLightTheme(),
          home: Scaffold(
            body: NotificationsScreen(
              role: AppRole.parent,
              source: LiveNotificationSource(api),
              today: DateTime(2026, 11, 18, 12),
              onOpen: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hôm nay'), findsOneWidget);
      expect(find.text('Trước đó'), findsOneWidget);
      expect(find.text('Thông báo của trường'), findsOneWidget);
      expect(find.text('Chưa đọc (1)'), findsOneWidget);

      await tester.tap(find.text('Đánh dấu đã đọc'));
      await tester.pumpAndSettle();
      expect(api.calls, contains('POST /me/notifications/read-all'));
      expect(find.text('Chưa đọc (0)'), findsOneWidget);
    },
  );
}
