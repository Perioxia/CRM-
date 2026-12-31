import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/auth_session.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';

/// The one transport behind every API call. Tests override it with a fake.
final httpAdapterProvider =
    Provider<HttpClientAdapter>((ref) => HttpClientAdapter());

final authSessionProvider = Provider<AuthSession>((ref) {
  final session = AuthSession(buildDio(ref.watch(httpAdapterProvider)));
  ref.onDispose(session.dispose);
  return session;
});

final apiClientProvider = Provider<ApiClient>((ref) {
  ref.watch(dataScopeProvider);
  return ApiClient(
    session: ref.watch(authSessionProvider),
    adapter: ref.watch(httpAdapterProvider),
  );
});

Dio buildDio(HttpClientAdapter adapter) => Dio(BaseOptions(
      baseUrl: AppConstants.apiBaseUrl,
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'Content-Type': 'application/json'},
    ))
      ..httpClientAdapter = adapter;

class ApiClient {
  final Dio dio;

  ApiClient({required AuthSession session, required HttpClientAdapter adapter})
      : dio = buildDio(adapter) {
    dio.interceptors.addAll([
      _AuthInterceptor(dio, session),
      _LoggingInterceptor(),
    ]);
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      dio.get<T>(path, queryParameters: queryParameters);

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Options? options,
    Map<String, dynamic>? queryParameters,
  }) =>
      dio.post<T>(path,
          data: data, options: options, queryParameters: queryParameters);

  Future<Response<T>> put<T>(String path, {dynamic data}) =>
      dio.put<T>(path, data: data);

  Future<Response<T>> patch<T>(String path, {dynamic data}) =>
      dio.patch<T>(path, data: data);

  Future<Response<T>> delete<T>(String path) => dio.delete<T>(path);
}

/// A 401 from these means wrong credentials or no session, never an expired one.
const _noRenew = {
  ApiEndpoints.login,
  ApiEndpoints.loginOtp,
  ApiEndpoints.refresh,
  ApiEndpoints.logout,
  ApiEndpoints.twoFactorVerify,
  ApiEndpoints.platformAuthLogin,
};

const _epochKey = 'authEpoch';
const _retriedKey = 'authRetried';
const _bearer = 'Bearer ';

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this._dio, this._session);

  final Dio _dio;
  final AuthSession _session;

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    try {
      final teamId = await SecureStorage.read(AppConstants.activeTeamKey);
      await _session.load();
      final epoch = options.extra[_epochKey] ??= _session.epoch;
      // A retry must never go out under whoever signed in after it was made.
      if (epoch != _session.epoch) {
        handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          error: const ApiException(message: sessionExpiredMessage),
        ));
        return;
      }
      if (teamId != null && teamId.isNotEmpty) {
        options.headers['X-Team-Id'] = teamId;
      }
      final token = _session.accessToken;
      if (token != null) options.headers['Authorization'] = '$_bearer$token';
      handler.next(options);
    } catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    final options = err.requestOptions;
    final sent = options.headers['Authorization'];
    if (err.response?.statusCode != 401 ||
        sent is! String ||
        options.extra[_retriedKey] == true ||
        options.extra[_epochKey] != _session.epoch ||
        _noRenew.contains(options.uri.path)) {
      handler.next(err);
      return;
    }
    try {
      final token = await _session.renew(sent.substring(_bearer.length));
      if (token == null) {
        handler.next(err.copyWith(
          error: const ApiException(
              statusCode: 401, message: sessionExpiredMessage),
        ));
        return;
      }
      options.extra[_retriedKey] = true;
      final data = options.data;
      if (data is FormData) options.data = data.clone();
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      handler.next(e);
    } catch (e) {
      handler.next(DioException(requestOptions: options, error: e));
    }
  }
}

class _LoggingInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
          '[API] ${err.requestOptions.method} ${err.requestOptions.path} → ${err.response?.statusCode ?? err.type.name}');
    }
    handler.next(err);
  }
}
