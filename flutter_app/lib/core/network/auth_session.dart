import 'dart:async';

import 'package:dio/dio.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';

/// The stored sign-in (access and refresh tokens) and its renewal.
///
/// The server treats a refresh token sent twice as stolen and ends every session,
/// so there is one renewal at a time for the whole app.
class AuthSession {
  AuthSession(this._http);

  /// Has no auth interceptor, so a refused renewal cannot trigger another one.
  final Dio _http;
  final _expired = StreamController<void>.broadcast();

  String? _access;
  String? _refresh;
  Future<void>? _loading;
  Future<String?>? _renewal;
  int _epoch = 0;

  /// Fires when the server refuses to renew the sign-in.
  Stream<void> get expired => _expired.stream;

  /// Changes on every sign-in and sign-out.
  int get epoch => _epoch;

  String? get accessToken => _access;
  String? get refreshToken => _refresh;

  Future<void> load() => _loading ??= _read();

  Future<void> _read() async {
    try {
      _access = await SecureStorage.read(AppConstants.tokenStorageKey);
      _refresh = await SecureStorage.read(AppConstants.refreshTokenKey);
    } catch (_) {
      _loading = null;
      rethrow;
    }
  }

  Future<void> start({required String access, String? refresh}) async {
    _epoch++;
    _access = access;
    _refresh = refresh;
    _loading = Future.value();
    await SecureStorage.delete(AppConstants.activeTeamKey);
    await SecureStorage.delete(AppConstants.platformAccessTokenKey);
    if (refresh == null) {
      await SecureStorage.delete(AppConstants.refreshTokenKey);
    } else {
      await SecureStorage.write(AppConstants.refreshTokenKey, refresh);
    }
    await SecureStorage.write(AppConstants.tokenStorageKey, access);
  }

  Future<void> clear() async {
    _epoch++;
    _access = null;
    _refresh = null;
    _loading = Future.value();
    await SecureStorage.delete(AppConstants.refreshTokenKey);
    await SecureStorage.delete(AppConstants.tokenStorageKey);
    await SecureStorage.delete(AppConstants.platformAccessTokenKey);
    await SecureStorage.delete(AppConstants.activeTeamKey);
  }

  /// Returns an access token to replace [rejected], or null when the sign-in is
  /// over. Throws, keeping the tokens, when the server cannot be reached.
  Future<String?> renew(String rejected) async {
    await load();
    // Nothing may be awaited between these checks and setting _renewal.
    final running = _renewal;
    if (running != null) return running;
    if (_access != null && _access != rejected) return _access;
    final refresh = _refresh;
    if (refresh == null) {
      await _expire();
      return null;
    }
    return _renewal = _rotate(refresh).whenComplete(() => _renewal = null);
  }

  /// Waits for a renewal in progress, so signing out sends the newest token.
  /// Its failure is reported by the request that asked for it.
  Future<void> settle() async {
    await _renewal?.then<void>((_) {}, onError: (Object _) {});
  }

  Future<String?> _rotate(String refresh) async {
    final epoch = _epoch;
    final Response<dynamic> response;
    try {
      response = await _http.post<dynamic>(
        ApiEndpoints.refresh,
        data: {'refresh_token': refresh},
      );
    } on DioException catch (e) {
      if (e.response?.statusCode != 401) rethrow;
      if (epoch == _epoch) await _expire();
      return null;
    }
    if (epoch != _epoch) return null;
    final body = response.data as Map;
    final access = body['access_token'] as String;
    final next = body['refresh_token'] as String;
    _access = access;
    _refresh = next;
    await SecureStorage.write(AppConstants.refreshTokenKey, next);
    await SecureStorage.write(AppConstants.tokenStorageKey, access);
    return access;
  }

  Future<void> _expire() async {
    if (_access == null && _refresh == null) return;
    await clear();
    _expired.add(null);
  }

  void dispose() => _expired.close();
}
