import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/features/teacher/daily_health/domain/clock_time_input.dart';

void main() {
  test('accepts common ways to type a time', () {
    const cases = {
      '9:25': '09:25',
      '09:25': '09:25',
      '9h25': '09:25',
      '9H25': '09:25',
      '9g25': '09:25',
      '9 giờ 25': '09:25',
      '9h25p': '09:25',
      '9.25': '09:25',
      '925': '09:25',
      '0925': '09:25',
      '1530': '15:30',
      '9h': '09:00',
      '9': '09:00',
      ' 23:59 ': '23:59',
      '0:00': '00:00',
    };
    cases.forEach((input, expected) {
      expect(normalizeClockTime(input), expected, reason: input);
    });
  });

  test('rejects text that is not a valid time', () {
    for (final input in ['', 'abc', '24:00', '9:60', '9:5', '12345', '9h2']) {
      expect(normalizeClockTime(input), isNull, reason: input);
    }
  });
}
