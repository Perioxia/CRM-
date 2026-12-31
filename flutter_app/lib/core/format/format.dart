import 'package:intl/intl.dart';

/// INR with Indian grouping. Paise are shown only when there are any, unless
/// [decimals] says otherwise. A missing amount shows as a dash.
String formatInr(num? value, {int? decimals}) {
  if (value == null) return '—';
  final digits = decimals ?? ((value * 100).round() % 100 == 0 ? 0 : 2);
  return NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: digits,
  ).format(value);
}

/// Short form for tiles and chart axes (thousand, lakh, crore).
String formatInrCompact(num? value) {
  if (value == null) return '—';
  return NumberFormat.compactCurrency(
    locale: 'en_IN',
    symbol: '₹',
  ).format(value);
}

final _dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _zone = RegExp(r'(Z|[+-]\d{2}(:?\d{2})?)$', caseSensitive: false);

/// Parses an API date into local time. `YYYY-MM-DD` is that calendar day, a
/// date-time without a zone is UTC. Returns null for empty or invalid input.
DateTime? parseApiDate(Object? raw) {
  if (raw == null) return null;
  if (raw is DateTime) return raw.toLocal();
  final text = raw.toString().trim();
  if (_dateOnly.hasMatch(text)) {
    final day = DateTime.tryParse(text);
    return day != null && formatApiDate(day) == text ? day : null;
  }
  final hasTime = text.length > 10;
  return DateTime.tryParse(hasTime && !_zone.hasMatch(text) ? '${text}Z' : text)
      ?.toLocal();
}

/// `5 Jan 2027`
String formatDate(Object? raw) {
  final date = parseApiDate(raw);
  return date == null ? '—' : DateFormat('d MMM yyyy').format(date);
}

/// `5 Jan 2027, 3:30 PM`; a date without a time shows the date alone.
String formatDateTime(Object? raw) {
  if (raw is String && _dateOnly.hasMatch(raw.trim())) return formatDate(raw);
  final date = parseApiDate(raw);
  return date == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(date);
}

/// `YYYY-MM-DD` of the local calendar day, for request bodies and queries.
String formatApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
