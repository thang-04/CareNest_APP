import 'package:flutter/foundation.dart';

/// Đồng hồ nghiệp vụ cho bản debug local và PWA trên môi trường dev.
class MobileDevClock extends ChangeNotifier {
  MobileDevClock({DateTime Function()? realNow})
    : _realNow = realNow ?? DateTime.now;

  static const headerName = 'X-Dev-Now';
  static const _vietnamOffset = Duration(hours: 7);

  final DateTime Function() _realNow;
  Duration? _offset;

  static bool supports(Uri uri) =>
      (kDebugMode &&
          const {
            'localhost',
            '127.0.0.1',
            '::1',
            '10.0.2.2',
          }.contains(uri.host)) ||
      (kIsWeb &&
          const String.fromEnvironment('APP_ENV') == 'development' &&
          uri.scheme == 'https' &&
          uri.host == 'app-dev.carenest.edu.vn' &&
          uri.port == 443);

  bool get active => _offset != null;
  DateTime get _effective => _realNow().toUtc().add(_offset ?? Duration.zero);

  DateTime get vietnamTime => _effective.add(_vietnamOffset);
  String? get requestTime => active ? _effective.toIso8601String() : null;

  DateTime businessNow() {
    if (!active) return _realNow();
    final time = vietnamTime;
    return DateTime(time.year, time.month, time.day, time.hour, time.minute);
  }

  void simulate(DateTime date, {required int hour, required int minute}) {
    final picked = DateTime.utc(date.year, date.month, date.day, hour, minute);
    _offset = picked.subtract(_vietnamOffset).difference(_realNow().toUtc());
    notifyListeners();
  }

  void reset() {
    if (_offset == null) return;
    _offset = null;
    notifyListeners();
  }
}
