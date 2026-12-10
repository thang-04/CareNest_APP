@TestOn('browser')
library;

import 'package:carenest_app/core/integration/mobile_dev_clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('PWA dev chỉ cho phép giả lập trên API HTTPS của app-dev', () {
    expect(
      MobileDevClock.supports(Uri.parse('https://app-dev.carenest.edu.vn/api')),
      const String.fromEnvironment('APP_ENV') == 'development',
    );
    for (final url in [
      '',
      'http://app-dev.carenest.edu.vn/api',
      'https://app-dev.carenest.edu.vn:8443/api',
      'https://app.carenest.edu.vn/api',
    ]) {
      expect(MobileDevClock.supports(Uri.parse(url)), isFalse);
    }
  });
}
