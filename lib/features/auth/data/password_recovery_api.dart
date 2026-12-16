import 'package:carenest_app/core/integration/mobile_api.dart';

class RecoveryRequest {
  const RecoveryRequest(this.id, this.resendAfter);
  final String id;
  final Duration resendAfter;
}

class PasswordRecoveryApi {
  const PasswordRecoveryApi(this._api);
  final MobileApi _api;
  static const _base = '/mobile/auth/password';

  Future<RecoveryRequest> forgot(String identifier) =>
      _request('forgot', {'identifier': identifier.trim()});

  Future<RecoveryRequest> resend(String id) =>
      _request('resend', {'requestId': id});

  Future<RecoveryRequest> _request(
    String action,
    Map<String, String> body,
  ) async {
    final data = await _api.publicJson('POST', '$_base/$action', body: body);
    if (data case {
      'requestId': final String id,
      'resendInSeconds': final int seconds,
    } when _validHandle(id) && seconds >= 0) {
      return RecoveryRequest(id, Duration(seconds: seconds));
    }
    throw const FormatException();
  }

  Future<String> verify(String id, String code) async {
    final data = await _api.publicJson(
      'POST',
      '$_base/verify',
      body: {'requestId': id, 'otp': code},
    );
    if (data case {'resetToken': final String token} when _validHandle(token)) {
      return token;
    }
    throw const FormatException();
  }

  Future<void> reset(String token, String password) async {
    final data = await _api.publicJson(
      'POST',
      '$_base/reset',
      body: {
        'token': token,
        'newPassword': password, // carenest:allow-secret — giá trị từ form
        'confirmPassword': password, // carenest:allow-secret — đã đối chiếu
      },
    );
    if (data != null) throw const FormatException();
  }

  bool _validHandle(String value) =>
      RegExp(r'^[A-Za-z0-9_-]{43}$').hasMatch(value);
}
