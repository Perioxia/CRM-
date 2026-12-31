import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';

DioException _bad(int status, Object? body) {
  final options = RequestOptions(path: '/api/x');
  return DioException.badResponse(
    statusCode: status,
    requestOptions: options,
    response:
        Response(requestOptions: options, statusCode: status, data: body),
  );
}

DioException _of(DioExceptionType type) =>
    DioException(requestOptions: RequestOptions(path: '/api/x'), type: type);

void main() {
  test('server detail is shown as is', () {
    expect(errorMessage(_bad(400, {'detail': 'Email already registered'})),
        'Email already registered');
  });

  test('validation errors name the field', () {
    final error = _bad(422, {
      'detail': [
        {
          'loc': ['body', 'full_name'],
          'msg': 'Field required',
        },
        {
          'loc': ['body'],
          'msg': 'Value error, Passwords do not match',
        },
      ],
    });

    expect(errorMessage(error),
        'Full name: Field required\nPasswords do not match');
  });

  test('timeouts and lost connections are plain language', () {
    expect(errorMessage(_of(DioExceptionType.receiveTimeout)),
        'The server took too long to respond. Please try again.');
    expect(errorMessage(_of(DioExceptionType.connectionError)),
        'No connection. Check your internet and try again.');
  });

  test('rate limits and server faults hide internals', () {
    expect(errorMessage(_bad(429, {'detail': 'x'})),
        'Too many attempts. Please try again later.');
    expect(errorMessage(_bad(500, {'detail': 'KeyError: secret'})),
        'Server error. Please try again in a moment.');
    expect(errorMessage(_bad(502, '<html>bad gateway</html>')),
        'Server error. Please try again in a moment.');
    expect(errorMessage(_bad(503, {'detail': 'No AI provider configured'})),
        'No AI provider configured');
  });

  test('a body without detail still reads as a sentence', () {
    expect(errorMessage(_bad(403, null)),
        'You do not have permission to do this.');
    expect(errorMessage(_bad(404, '')), 'Not found.');
  });

  test('raw exception text never reaches the user', () {
    expect(errorMessage(StateError('Bad state: no element')),
        'Something went wrong. Please try again.');
    expect(errorMessage(_of(DioExceptionType.unknown)),
        'Something went wrong. Please try again.');
    expect(const ApiException(message: 'Select a team first.').toString(),
        'Select a team first.');
  });
}
