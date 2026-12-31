import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';

const platformSessionExpiredMessage =
    'Platform access expired. Enter your password again.';

/// Whether a platform JWT is stored (password login completed platform exchange).
final platformTokenPresentProvider = FutureProvider<bool>((ref) async {
  ref.watch(dataScopeProvider);
  final t = await SecureStorage.read(AppConstants.platformAccessTokenKey);
  return t != null && t.isNotEmpty;
});

final platformApiClientProvider = Provider<PlatformApiClient>((ref) {
  ref.watch(dataScopeProvider);
  final container = ref.container;
  return PlatformApiClient(
    adapter: ref.watch(httpAdapterProvider),
    onTokenRejected: () => container.invalidate(platformTokenPresentProvider),
  );
});

/// Calls `/api/platform/*` with `Authorization: Bearer <platform_access_token>`.
/// That token cannot be renewed: once refused it is dropped and the operator
/// enters their password again.
class PlatformApiClient {
  final Dio dio;

  PlatformApiClient({
    required HttpClientAdapter adapter,
    required void Function() onTokenRejected,
  }) : dio = buildDio(adapter) {
    dio.interceptors.add(_PlatformAuthInterceptor(onTokenRejected));
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      dio.get<T>(path, queryParameters: queryParameters);

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) =>
      dio.post<T>(path,
          data: data, queryParameters: queryParameters, options: options);

  Future<Response<T>> patch<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) =>
      dio.patch<T>(path, queryParameters: queryParameters);
}

class _PlatformAuthInterceptor extends Interceptor {
  _PlatformAuthInterceptor(this._onTokenRejected);

  final void Function() _onTokenRejected;

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    try {
      final t = await SecureStorage.read(AppConstants.platformAccessTokenKey);
      if (t != null && t.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $t';
      }
      handler.next(options);
    } catch (e) {
      handler.reject(DioException(requestOptions: options, error: e));
    }
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode != 401) {
      handler.next(err);
      return;
    }
    try {
      final t = await SecureStorage.read(AppConstants.platformAccessTokenKey);
      if (t != null && err.requestOptions.headers['Authorization'] == 'Bearer $t') {
        await SecureStorage.delete(AppConstants.platformAccessTokenKey);
        _onTokenRejected();
      }
      handler.next(err.copyWith(
        error: const ApiException(
            statusCode: 401, message: platformSessionExpiredMessage),
      ));
    } catch (e) {
      handler.next(err.copyWith(error: e));
    }
  }
}
