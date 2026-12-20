import 'package:flutter_test/flutter_test.dart';

import 'package:carenest_app/core/utils/date_labels.dart';

void main() {
  test('range_sameYear_writesFromTo', () {
    final from = DateTime(2026, 12, 21);
    final to = DateTime(2026, 12, 25);
    expect(DateLabels.range(from, to), 'Từ 21/12 đến 25/12/2026');
    expect(DateLabels.range(from, to, inline: true), 'từ 21/12 đến 25/12/2026');
  });

  test('range_acrossNewYear_writesBothYears', () {
    expect(
      DateLabels.range(DateTime(2026, 12, 28), DateTime(2027, 1, 1)),
      'Từ 28/12/2026 đến 01/01/2027',
    );
  });

  test('range_oneDay_writesThatDate', () {
    final day = DateTime(2026, 10, 2);
    expect(DateLabels.range(day, day), '02/10/2026');
  });
}
