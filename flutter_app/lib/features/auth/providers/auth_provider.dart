import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/auth_session.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/router/sales_home.dart';
import 'package:perioxia_crm/data/models/login_result.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';

enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
  mfaChallenge,
  mfaSetup,

  /// Signed in, but the server could not be reached to confirm it.
  offline,
}

class AuthState {
  final AuthStatus status;
  final User? user;
  final String? error;
  final String? mfaToken;
  final String? setupToken;
  final String? pendingEmail;
  final String? pendingPassword;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.error,
    this.mfaToken,
    this.setupToken,
    this.pendingEmail,
    this.pendingPassword,
  });

  AuthState copyWith({
    AuthStatus? status,
    User? user,
    String? error,
    String? mfaToken,
    String? setupToken,
    String? pendingEmail,
    String? pendingPassword,
  }) => AuthState(
    status: status ?? this.status,
    user: user ?? this.user,
    error: error,
    mfaToken: mfaToken ?? this.mfaToken,
    setupToken: setupToken ?? this.setupToken,
    pendingEmail: pendingEmail ?? this.pendingEmail,
    pendingPassword: pendingPassword ?? this.pendingPassword,
  );
}

class AuthNotifier extends Notifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);
  AuthSession get _session => ref.read(authSessionProvider);

  @override
  AuthState build() {
    final sub = ref
        .watch(authSessionProvider)
        .expired
        .listen((_) => _onSessionExpired());
    ref.onDispose(sub.cancel);
    Future.microtask(checkAuth);
    return const AuthState();
  }

  /// Confirms the stored sign-in. Only the server refusing it signs the user out.
  Future<void> checkAuth() async {
    if (!ref.mounted) return;
    state = const AuthState(status: AuthStatus.loading);
    final session = _session;
    try {
      await session.load();
    } on PlatformException catch (e) {
      debugPrint('Secure storage read failed: ${e.code}');
      await _endSession(
        'Could not read your saved sign-in. Please sign in again.',
      );
      return;
    }
    // A version that stored only an access token cannot renew it.
    if (session.refreshToken == null) {
      await _endSession(null);
      return;
    }
    try {
      final user = await _repo.getMe();
      if (!ref.mounted || session.refreshToken == null) return;
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } catch (e) {
      if (!ref.mounted) return;
      final status = e is DioException ? e.response?.statusCode : null;
      if (status == 401) {
        await _endSession(sessionExpiredMessage);
      } else if (status == 403) {
        await _endSession(errorMessage(e));
      } else {
        state = AuthState(status: AuthStatus.offline, error: errorMessage(e));
      }
    }
  }

  Future<void> retry() => checkAuth();

  Future<void> _endSession(String? message) async {
    try {
      await _session.clear();
    } on PlatformException catch (e) {
      // The session is already dropped from memory, so sign-out still happens.
      debugPrint('Secure storage clear failed: ${e.code}');
    }
    if (!ref.mounted) return;
    _signedOut(message);
  }

  void _signedOut(String? message) {
    state = AuthState(status: AuthStatus.unauthenticated, error: message);
    ref.read(dataScopeProvider.notifier).reset();
  }

  void _onSessionExpired() {
    if (state.status == AuthStatus.authenticated ||
        state.status == AuthStatus.offline) {
      _signedOut(sessionExpiredMessage);
    }
  }

  Future<void> _finishComplete(
    LoginResult result,
    String email,
    String password,
  ) async {
    final user = result.user!;
    if (_isPlatformAdminUser(user) && password.isNotEmpty) {
      try {
        await _repo.obtainPlatformToken(email, password);
      } on DioException catch (e) {
        // The platform screens show a banner asking for the password instead.
        debugPrint('Platform sign-in failed: ${e.response?.statusCode}');
      }
    }
    ref.read(dataScopeProvider.notifier).reset();
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }

  Future<void> _applyLoginResult(
    LoginResult result,
    String email,
    String password,
  ) async {
    if (result.mfaRequired && (result.mfaToken ?? '').isNotEmpty) {
      state = AuthState(
        status: AuthStatus.mfaChallenge,
        mfaToken: result.mfaToken,
        pendingEmail: email,
        pendingPassword: password,
      );
      return;
    }
    if (result.mfaSetupRequired && (result.setupToken ?? '').isNotEmpty) {
      state = AuthState(
        status: AuthStatus.mfaSetup,
        setupToken: result.setupToken,
        pendingEmail: email,
      );
      return;
    }
    if (result.isComplete) {
      await _finishComplete(result, email, password);
      return;
    }
    state = const AuthState(
      status: AuthStatus.error,
      error: 'Login failed. Please try again.',
    );
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final result = await _repo.login(email, password);
      await _applyLoginResult(result, email, password);
    } on DioException catch (e) {
      state = AuthState(status: AuthStatus.error, error: errorMessage(e));
    } catch (e) {
      state = const AuthState(
        status: AuthStatus.error,
        error: 'Login failed. Please try again.',
      );
    }
  }

  Future<void> requestOtp(String email) async {
    await _repo.requestOtp(email);
  }

  Future<void> loginOtp(String email, String otpCode) async {
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final result = await _repo.loginOtp(email, otpCode);
      await _applyLoginResult(result, email, '');
    } on DioException catch (e) {
      state = AuthState(status: AuthStatus.error, error: errorMessage(e));
    } catch (e) {
      state = const AuthState(
        status: AuthStatus.error,
        error: 'OTP verification failed.',
      );
    }
  }

  Future<void> verifyMfa(String code) async {
    final token = state.mfaToken;
    if (token == null || token.isEmpty) {
      state = const AuthState(
        status: AuthStatus.error,
        error: 'Session expired. Sign in again.',
      );
      return;
    }
    final email = state.pendingEmail ?? '';
    final password = state.pendingPassword ?? '';
    state = state.copyWith(status: AuthStatus.loading, error: null);
    try {
      final result = await _repo.verify2fa(mfaToken: token, code: code);
      if (result.isComplete) {
        await _finishComplete(result, email, password);
      } else {
        state = const AuthState(
          status: AuthStatus.error,
          error: 'Verification failed.',
        );
      }
    } on DioException catch (e) {
      state = AuthState(
        status: AuthStatus.mfaChallenge,
        error: errorMessage(e),
        mfaToken: token,
        pendingEmail: email,
        pendingPassword: password,
      );
    } catch (_) {
      state = AuthState(
        status: AuthStatus.mfaChallenge,
        error: 'Verification failed. Please try again.',
        mfaToken: token,
        pendingEmail: email,
        pendingPassword: password,
      );
    }
  }

  Future<void> completeAppSso(String code, String verifier) async {
    state = const AuthState(status: AuthStatus.loading);
    try {
      final result = await _repo.exchangeAppSso(code, verifier);
      await _applyLoginResult(result, result.user?.email ?? '', '');
    } on DioException catch (e) {
      state = AuthState(status: AuthStatus.error, error: errorMessage(e));
    }
  }

  /// Takes over the session a provider sign-in produced.
  Future<void> completeSso({
    required String access,
    required String refresh,
  }) async {
    state = const AuthState(status: AuthStatus.loading);
    try {
      await _session.start(access: access, refresh: refresh);
      final user = await _repo.getMe();
      if (!ref.mounted) return;
      ref.read(dataScopeProvider.notifier).reset();
      state = AuthState(status: AuthStatus.authenticated, user: user);
    } on DioException catch (e) {
      await _endSession(errorMessage(e));
    }
  }

  /// A provider sign-in that still needs the second factor.
  void ssoChallenge({String? mfaToken, String? setupToken}) {
    state = AuthState(
      status: mfaToken != null ? AuthStatus.mfaChallenge : AuthStatus.mfaSetup,
      mfaToken: mfaToken,
      setupToken: setupToken,
    );
  }

  void cancelMfa() {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Signs out on this device even when the server cannot be reached.
  Future<void> logout() async {
    String? warning;
    final session = _session;
    await session.settle();
    try {
      await _repo.logout();
    } on DioException {
      warning = 'Signed out on this phone, but the server could not be reached to end the session.';
    } finally {
      await _endSession(warning);
    }
  }

  /// Deletes the account on the server, then forgets the session here.
  Future<void> deleteAccount(String password) async {
    await _repo.deleteAccount(password);
    await _endSession(null);
  }

  /// For platform admins who signed in with OTP: obtain platform JWT using password.
  /// Returns `null` on success, or an error message.
  Future<String?> exchangePlatformTokenWithPassword(String password) async {
    final u = state.user;
    if (u == null) return 'Not signed in';
    final email = u.email;
    if (email.isEmpty) return 'No email on file';
    if (password.isEmpty) return 'Enter your password';
    if (!_isPlatformAdminUser(u)) {
      return 'Not a platform operator account';
    }
    try {
      await _repo.obtainPlatformToken(email, password);
      ref.read(dataScopeProvider.notifier).reset();
      return null;
    } on DioException catch (e) {
      return errorMessage(e);
    } catch (_) {
      return 'Could not obtain platform token';
    }
  }

  String get dashboardRoute => homePathForUser(state.user);

  static bool _isPlatformAdminUser(User u) =>
      u.role == 'admin' && u.companyId == null;
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);
