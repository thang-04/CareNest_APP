import 'package:carenest_app/core/integration/mobile_api.dart';

abstract interface class ChangePasswordGateway {
  Future<void> change(String current, String next);
}

/// Đổi mật khẩu của chính mình (`PUT /me/password`); thành công ⇒ BE hủy mọi phiên của tài khoản.
class ChangePasswordApi implements ChangePasswordGateway {
  ChangePasswordApi(this._api);
  final MobileApi _api;

  @override
  Future<void> change(String current, String next) async {
    await _api.json(
      'PUT',
      '/me/password',
      body: {
        'currentPassword': current, // carenest:allow-secret — trường request
        'newPassword': next, // carenest:allow-secret — trường request
        'confirmPassword': next, // carenest:allow-secret — trường request
      },
    );
  }
}
