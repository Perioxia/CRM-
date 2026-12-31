/// Readers for API envelopes. A missing or wrongly shaped key throws, so the
/// screen shows an error instead of an empty list or a row of zeros.
library;

Map<String, dynamic> jsonObject(Object? raw) =>
    Map<String, dynamic>.from(raw as Map);

List<T> jsonRows<T>(Object? raw, T Function(Map<String, dynamic>) parse) => [
  for (final row in raw as List) parse(jsonObject(row)),
];
