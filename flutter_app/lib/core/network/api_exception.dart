import 'dart:io';

import 'package:dio/dio.dart';

const sessionExpiredMessage = 'Session expired. Please sign in again.';
const _unexpectedMessage = 'Something went wrong. Please try again.';

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final dynamic data;

  const ApiException({this.statusCode, required this.message, this.data});

  factory ApiException.fromDioError(DioException error) {
    final cause = error.error;
    if (cause is ApiException) return cause;
    final response = error.response;
    return ApiException(
      statusCode: response?.statusCode,
      message: switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout ||
        DioExceptionType.transformTimeout =>
          'The server took too long to respond. Please try again.',
        DioExceptionType.connectionError =>
          'No connection. Check your internet and try again.',
        DioExceptionType.badCertificate =>
          'Could not make a secure connection to the server.',
        DioExceptionType.cancel => 'The request was cancelled.',
        DioExceptionType.badResponse =>
          _responseMessage(response?.statusCode, response?.data),
        // A connection dropped part way surfaces as an unknown IOException.
        DioExceptionType.unknown when cause is IOException =>
          'No connection. Check your internet and try again.',
        DioExceptionType.unknown => _unexpectedMessage,
      },
      data: response?.data,
    );
  }

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isRateLimited => statusCode == 429;

  @override
  String toString() => message;
}

/// The text to show a user for anything thrown by a load or a write.
String errorMessage(Object error) => switch (error) {
      ApiException e => e.message,
      DioException e => ApiException.fromDioError(e).message,
      _ => _unexpectedMessage,
    };

String _responseMessage(int? status, dynamic body) {
  if (status == 429) return 'Too many attempts. Please try again later.';
  // A 500 body can carry an internal exception, so it is never shown.
  if (status == 500) return 'Server error. Please try again in a moment.';

  final detail =
      body is Map ? body['detail'] ?? body['message'] ?? body['error'] : null;
  final text = switch (detail) {
    String s => s,
    List<dynamic> items => _validationMessage(items),
    Map<dynamic, dynamic> m => (m['message'] ?? m['msg'])?.toString(),
    _ => null,
  };
  if (text != null && text.trim().isNotEmpty) return text;

  return switch (status) {
    401 => 'Please sign in again.',
    403 => 'You do not have permission to do this.',
    404 => 'Not found.',
    413 => 'That file is too large.',
    != null && >= 500 => 'Server error. Please try again in a moment.',
    _ => _unexpectedMessage,
  };
}

/// FastAPI reports invalid input as `[{loc: [...], msg: ...}]`.
String _validationMessage(List<dynamic> items) => items
    .whereType<Map<dynamic, dynamic>>()
    .map((item) {
      final message = (item['msg']?.toString() ?? '')
          .replaceFirst(RegExp(r'^Value error, '), '');
      final loc = item['loc'];
      final field = loc is List && loc.length > 1 && loc.last is String
          ? (loc.last as String).replaceAll('_', ' ')
          : '';
      if (field.isEmpty) return message;
      return '${field[0].toUpperCase()}${field.substring(1)}: $message';
    })
    .where((line) => line.isNotEmpty)
    .join('\n');
