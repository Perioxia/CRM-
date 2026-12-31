import 'package:perioxia_crm/core/network/api_exception.dart';

const unexpectedResponseMessage = 'The server sent an unexpected response.';

/// Strict readers: a missing or renamed key is an error on screen, never an
/// empty list or a zero.
Map<String, dynamic> jsonObject(Object? value) => value is Map
    ? Map<String, dynamic>.from(value)
    : throw const ApiException(message: unexpectedResponseMessage);

T jsonField<T>(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (json.containsKey(key) && value is T) return value;
  throw ApiException(message: unexpectedResponseMessage, data: key);
}

List<Map<String, dynamic>> jsonRows(Object? value) => value is List
    ? value.map(jsonObject).toList()
    : throw const ApiException(message: unexpectedResponseMessage);

List<Map<String, dynamic>> jsonList(Map<String, dynamic> json, String key) =>
    jsonRows(jsonField<List<dynamic>>(json, key));
