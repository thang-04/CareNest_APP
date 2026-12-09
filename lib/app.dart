import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';

import 'package:carenest_app/core/theme/app_theme.dart';
import 'package:carenest_app/core/widgets/app_avatar.dart';
import 'package:carenest_app/routing/app_router.dart';
import 'package:carenest_app/core/integration/mobile_api.dart';
import 'package:carenest_app/core/integration/mobile_config.dart';
import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:carenest_app/core/integration/mobile_session.dart';
import 'package:carenest_app/core/widgets/mobile_dev_clock_control.dart';
import 'package:carenest_app/features/shared/notifications/data/push_coordinator.dart';

class CareNestApp extends StatefulWidget {
  const CareNestApp({super.key});

  @override
  State<CareNestApp> createState() => _CareNestAppState();
}

class _CareNestAppState extends State<CareNestApp> {
  // Giữ một router suốt vòng đời app, không tạo lại mỗi lần build
  late final MobileSession _session = MobileSession();
  final _devClock = MobileDevClock();
  late final MobileApi _api = MobileApi(_session, devClock: _devClock);
  late final _devControlUpdates = Listenable.merge([_session, _devClock]);
  bool _devClockDialogOpen = false;
  late final GoRouter _router = buildAppRouter(
    session: _session,
    api: _api,
    signIn: _signIn,
    signInWithPassword: _signInWithPassword, // carenest:allow-secret — callback
    setupPassword: _session.setupPassword, // carenest:allow-secret — callback
    signOut: _signOut,
    onPasswordChanged: _endAfterPasswordChange,
    signInAs: _returnToLogin,
  );
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();
  final Set<PushIssue> _shownPushIssues = {};
  late final PushCoordinator _push = PushCoordinator(
    _session,
    _api,
    (id) => _router.go('/live/notifications/$id'),
    onForeground: (id) {
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: const Text('Bạn có thông báo mới.'),
          action: SnackBarAction(label: 'Xem', onPressed: () => _push.open(id)),
        ),
      );
    },
    onIssue: _showPushIssue,
  );

  void _showPushIssue(PushIssue issue) {
    if (!_shownPushIssues.add(issue)) return;
    final message = switch (issue) {
      PushIssue.unavailable =>
        'Chưa bật được thông báo đẩy trên bản này. Thông báo trong App vẫn dùng được.',
      PushIssue.permissionDenied =>
        'Bạn đang tắt quyền thông báo. Hãy bật lại trong Cài đặt điện thoại.',
      PushIssue.tokenUnavailable || PushIssue.registrationFailed =>
        'Chưa kết nối được thông báo đẩy. Thông báo trong App vẫn dùng được.',
    };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _messengerKey.currentState?.showSnackBar(
        SnackBar(content: Text(message)),
      );
    });
  }

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    await _push.initialize();
    await _session.restore();
    if (_session.signedIn) {
      try {
        await _push.startSession();
      } catch (_) {
        /* Danh sách vẫn dùng được khi đăng ký push lỗi. */
      }
    }
  }

  Future<void> _signIn({String? loginHint}) async {
    await _session.signIn(loginHint: loginHint);
    try {
      await _push.startSession();
    } catch (_) {
      /* Không chặn đọc thông báo trong App. */
    }
  }

  Future<void> _signInWithPassword(String identifier, String password) async {
    await _session.signInWithPassword(identifier, password);
    try {
      await _push.startSession();
    } catch (_) {
      /* Không chặn đọc thông báo trong App. */
    }
  }

  Future<void> _returnToLogin(String username) async {
    _router.go('/login?identifier=${Uri.encodeComponent(username)}');
  }

  Future<void> _signOut() async {
    final removed = await _push.stopSession();
    await _session.signOut();
    _router.go('/login');
    _devClock.reset();
    if (!removed && mounted) {
      _messengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text(
            'Đã đăng xuất trên máy; chưa thể hủy đăng ký thông báo khi ngoại tuyến.',
          ),
        ),
      );
    }
  }

  Future<void> _endAfterPasswordChange() async {
    await _session.endAfterPasswordChange();
    // Phiên cũ đã hết hiệu lực ở máy chủ: chỉ dừng push trên máy, lần đăng nhập sau đăng ký lại
    await _push.stopSession();
    _router.go('/login');
    _devClock.reset();
  }

  Future<void> _openDevClock() async {
    final overlay = _router.routerDelegate.navigatorKey.currentState?.overlay;
    if (overlay == null || _devClockDialogOpen) return;
    setState(() => _devClockDialogOpen = true);
    try {
      await showMobileDevClock(overlay.context, _devClock);
    } finally {
      if (mounted) setState(() => _devClockDialogOpen = false);
    }
  }

  @override
  void dispose() {
    _push.dispose();
    _session.dispose();
    _router.dispose();
    _devClock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      child: MaterialApp.router(
        scaffoldMessengerKey: _messengerKey,
        title: 'CareNest',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        themeMode: ThemeMode.light,
        locale: const Locale('vi'),
        supportedLocales: const [Locale('vi')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: _router,
        builder: (context, child) {
          final content = ColoredBox(
            color: Theme.of(context).scaffoldBackgroundColor,
            child: SafeArea(
              top: false,
              left: false,
              right: false,
              child: child!,
            ),
          );
          if (!MobileDevClock.supports(Uri.parse(MobileConfig.apiBaseUrl))) {
            return content;
          }
          return ListenableBuilder(
            listenable: _devControlUpdates,
            child: content,
            builder: (context, child) => Stack(
              fit: StackFit.expand,
              children: [
                ?child,
                if (_session.signedIn && !_devClockDialogOpen)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12, bottom: 78),
                        child: FilledButton.tonal(
                          onPressed: _openDevClock,
                          child: Text(
                            _devClock.active ? 'DEV · Giả lập' : 'DEV',
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
      builder: (context, child) => AvatarPhotoScope(
        load: _session.signedIn ? _api.binary : null,
        generation: _session.generation,
        child: child!,
      ),
    );
  }
}
