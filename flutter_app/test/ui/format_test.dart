import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/format/format.dart';

void main() {
  test('INR uses Indian grouping and shows paise only when there are any', () {
    expect(formatInr(0), '₹0');
    expect(formatInr(1234567), '₹12,34,567');
    expect(formatInr(1234567.5), '₹12,34,567.50');
    expect(formatInr(100000, decimals: 2), '₹1,00,000.00');
    expect(formatInr(-123456), '-₹1,23,456');
    expect(formatInr(99.999), '₹100');
    expect(formatInr(null), '—');
  });

  test('compact INR uses lakh and crore', () {
    expect(formatInrCompact(250000), '₹2.5L');
    expect(formatInrCompact(30000000), '₹3Cr');
    expect(formatInrCompact(null), '—');
  });

  test('a date-only value is that calendar day in local time', () {
    final day = parseApiDate('2027-01-05')!;
    expect((day.year, day.month, day.day, day.hour), (2027, 1, 5, 0));
    expect(day.isUtc, isFalse);
    expect(formatDate('2027-01-05'), '5 Jan 2027');
    expect(formatDateTime('2027-01-05'), '5 Jan 2027');
    expect(formatApiDate(day), '2027-01-05');
  });

  test('a timestamp without a zone is UTC', () {
    final expected = DateTime.utc(2027, 1, 5, 18, 30).toLocal();
    for (final raw in [
      '2027-01-05T18:30:00',
      '2027-01-05 18:30:00',
      '2027-01-05T18:30:00Z',
      '2027-01-05T18:30:00+00:00',
      '2027-01-06T00:00:00+05:30',
    ]) {
      expect(parseApiDate(raw), expected, reason: raw);
    }
  });

  test('empty and impossible dates are refused', () {
    for (final raw in [null, '', 'soon', '2027-02-30']) {
      expect(parseApiDate(raw), isNull, reason: '$raw');
      expect(formatDate(raw), '—');
      expect(formatDateTime(raw), '—');
    }
  });
}
