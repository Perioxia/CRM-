import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';

/// What the sign-in pages of a provider ended with.
sealed class SsoOutcome {
  const SsoOutcome();
}

/// The server set the session cookies.
final class SsoSignedIn extends SsoOutcome {
  const SsoSignedIn();
}

final class SsoNeedsCode extends SsoOutcome {
  const SsoNeedsCode(this.mfaToken);
  final String mfaToken;
}

final class SsoNeedsSetup extends SsoOutcome {
  const SsoNeedsSetup(this.setupToken);
  final String setupToken;
}

final class SsoFailed extends SsoOutcome {
  const SsoFailed(this.message);

  /// An English source for `context.t`.
  final String message;
}

/// The wording of the web login page, for the `oauth_error` codes.
String ssoErrorMessage(String code) =>
    _ssoErrors[code] ?? 'Sign-in failed. Try again.';

const _ssoErrors = {
  'no_account': 'No account exists for that email. Ask your admin for an invite, or sign up.',
  'disabled': 'This account is disabled.',
  'company': 'Your company account is not active.',
  'provider': 'That sign-in provider is not available.',
  'denied': 'Sign-in was cancelled or failed. Try again.',
};

/// The server ends every provider flow on the web app's `/login`, saying how it
/// went in the query. Null while the flow is still on its way.
SsoOutcome? ssoOutcome(Uri url) {
  if (url.path != '/login') return null;
  final query = url.queryParameters;
  final error = query['oauth_error'];
  if (error != null) {
    return SsoFailed(ssoErrorMessage(error));
  }
  final mfa = query['mfa_token'];
  if (query['mfa_required'] == '1' && mfa != null) return SsoNeedsCode(mfa);
  final setup = query['setup_token'];
  if (query['mfa_setup_required'] == '1' && setup != null) {
    return SsoNeedsSetup(setup);
  }
  return query['oauth'] == 'success' ? const SsoSignedIn() : null;
}

/// Kept while the browser is open, which may outlive the app's process.
const ssoVerifierKey = 'sso_verifier';

final ssoBrowserProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (url) => launchUrl(url, mode: LaunchMode.externalApplication),
);

/// Google or Microsoft in the phone's browser, which comes back to `/sso`.
/// False when no browser could be opened.
Future<bool> openProviderSignIn(
  Future<bool> Function(Uri) open,
  String provider,
) async {
  final random = Random.secure();
  String encode(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
  final verifier = encode(List.generate(32, (_) => random.nextInt(256)));
  await SecureStorage.write(ssoVerifierKey, verifier);
  final challenge = encode(sha256.convert(utf8.encode(verifier)).bytes);
  return open(
    Uri.parse(AppConstants.apiBaseUrl)
        .resolve('/api/auth/oauth/$provider/start')
        .replace(queryParameters: {'app_challenge': challenge}),
  );
}

typedef SsoProviders = ({bool google, bool microsoft});

final ssoProvidersProvider = FutureProvider.autoDispose<SsoProviders>((
  ref,
) async {
  final response = await buildDio(ref.watch(httpAdapterProvider))
      .get<dynamic>('/api/auth/oauth/providers');
  final json = response.data as Map<String, dynamic>;
  return (google: json['google'] as bool, microsoft: json['microsoft'] as bool);
});

/// Why company SSO cannot start for [code], or null when it can. Asked first,
/// so a wrong code is not answered with a page of raw JSON.
Future<String?> checkSaml(HttpClientAdapter adapter, String code) async {
  try {
    await buildDio(adapter).get<dynamic>(
      '/api/auth/saml/${Uri.encodeComponent(code)}/start',
      options: Options(
        followRedirects: false,
        validateStatus: (status) => status != null && status < 400,
      ),
    );
    return null;
  } on DioException catch (error) {
    return errorMessage(error);
  }
}
