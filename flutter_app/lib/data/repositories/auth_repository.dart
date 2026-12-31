import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/auth_session.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:perioxia_crm/data/models/login_result.dart';
import 'package:perioxia_crm/data/models/user.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(authSessionProvider),
  );
});

class AuthRepository {
  final ApiClient _api;
  final AuthSession _session;

  AuthRepository(this._api, this._session);

  Future<LoginResult> _signIn(Response<dynamic> response) async {
    final result =
        LoginResult.fromJson(Map<String, dynamic>.from(response.data as Map));
    if (result.isComplete) {
      await _session.start(
        access: result.accessToken!,
        refresh: result.refreshToken,
      );
    }
    return result;
  }

  Future<LoginResult> login(String email, String password) async {
    final response = await _api.post(
      ApiEndpoints.login,
      data: 'username=${Uri.encodeComponent(email)}&password=${Uri.encodeComponent(password)}',
      options: Options(contentType: 'application/x-www-form-urlencoded'),
    );
    return _signIn(response);
  }

  Future<User> getMe() async {
    final response = await _api.get(ApiEndpoints.me);
    return User.fromJson(response.data);
  }

  /// Ends the session on the server. The stored tokens are the caller's to clear.
  Future<void> logout() async {
    await _session.load();
    await _api.post(
      ApiEndpoints.logout,
      data: {'refresh_token': _session.refreshToken},
    );
  }

  Future<void> deleteAccount(String password) => _api.post(
    ApiEndpoints.deleteAccount,
    data: {'password': password},
  );

  /// Exchanges credentials for a platform-scoped JWT (`audience=platform`).
  /// Required for `/api/platform/*`. Call after main login when [User.isPlatformAdmin].
  Future<void> obtainPlatformToken(String email, String password) async {
    final response = await _api.post(
      ApiEndpoints.platformAuthLogin,
      data:
          'username=${Uri.encodeComponent(email)}&password=${Uri.encodeComponent(password)}',
      options: Options(contentType: 'application/x-www-form-urlencoded'),
    );
    final token = response.data['access_token'] as String?;
    if (token != null && token.isNotEmpty) {
      await SecureStorage.write(AppConstants.platformAccessTokenKey, token);
    }
  }

  Future<void> requestOtp(String email) async {
    await _api.post(ApiEndpoints.requestOtp, data: {'email': email});
  }

  /// Swaps the code from a browser sign-in for a session.
  Future<LoginResult> exchangeAppSso(String code, String verifier) async {
    final response = await _api.post(
      '/api/auth/oauth/exchange',
      data: {'code': code, 'verifier': verifier},
    );
    return _signIn(response);
  }

  Future<LoginResult> loginOtp(String email, String otpCode) async {
    final response = await _api.post(
      ApiEndpoints.loginOtp,
      data: {'email': email, 'otp_code': otpCode},
    );
    return _signIn(response);
  }

  Future<LoginResult> verify2fa({required String mfaToken, required String code}) async {
    final response = await _api.post(
      ApiEndpoints.twoFactorVerify,
      data: {'mfa_token': mfaToken, 'code': code},
    );
    return _signIn(response);
  }

  Future<Map<String, dynamic>> twoFactorSetup({String? setupToken}) async {
    final response = await _api.post(
      ApiEndpoints.twoFactorSetup,
      data: {},
      options: setupToken != null && setupToken.isNotEmpty
          ? Options(headers: {'X-Setup-Token': setupToken})
          : null,
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<List<String>> twoFactorConfirm({required String code, String? setupToken}) async {
    final response = await _api.post(
      ApiEndpoints.twoFactorConfirm,
      data: {'code': code},
      options: setupToken != null && setupToken.isNotEmpty
          ? Options(headers: {'X-Setup-Token': setupToken})
          : null,
    );
    return List<String>.from(response.data['recovery_codes'] as List);
  }

  Future<Map<String, dynamic>> twoFactorStatus() async {
    final response = await _api.get(ApiEndpoints.twoFactorStatus);
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> twoFactorDisable(String password) async {
    await _api.post(ApiEndpoints.twoFactorDisable, data: {'password': password});
  }

  /// Replaces every recovery code with a new set.
  Future<List<String>> twoFactorRegenerate(String password) async {
    final response = await _api.post(
      '/api/auth/2fa/recovery-codes/regenerate',
      data: {'password': password},
    );
    return List<String>.from(response.data['recovery_codes'] as List);
  }

  Future<void> forgotPassword(String email) async {
    await _api.post(ApiEndpoints.forgotPassword, data: {'email': email});
  }

  Future<void> resetPassword({
    required String email,
    required String otpCode,
    required String newPassword,
  }) async {
    await _api.post(
      ApiEndpoints.resetPassword,
      data: {
        'email': email,
        'otp_code': otpCode,
        'new_password': newPassword,
      },
    );
  }

  /// New company registration (pending platform approval). Does not sign in.
  Future<void> signup({
    required String email,
    required String fullName,
    required String password,
    String? companyName,
    String? phone,
  }) async {
    await _api.post(
      ApiEndpoints.signup,
      data: {
        'email': email,
        'full_name': fullName,
        'password': password,
        if (companyName != null && companyName.isNotEmpty)
          'company_name': companyName,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
      },
    );
  }

  /// Creates the invited account and returns its email. The response carries no
  /// refresh token, so the caller signs in afterwards.
  Future<String> acceptInvite({
    required String token,
    required String password,
  }) async {
    final response = await _api.post(
      ApiEndpoints.acceptInvite(token),
      data: {'password': password},
    );
    return response.data['user']['email'] as String;
  }
}
