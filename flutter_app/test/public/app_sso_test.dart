import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/auth/sso.dart';

import '../net/fake_server.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'the browser is sent the hash of a verifier kept on the phone',
    () async {
      storeTokens(access: null, refresh: null);
      Uri? opened;

      await openProviderSignIn((url) async {
        opened = url;
        return true;
      }, 'google');

      final verifier = (await SecureStorage.read(ssoVerifierKey))!;
      expect(verifier, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
      expect(opened!.path, '/api/auth/oauth/google/start');
      expect(
        opened!.queryParameters['app_challenge'],
        base64Url
            .encode(sha256.convert(utf8.encode(verifier)).bytes)
            .replaceAll('=', ''),
      );
    },
  );

  Future<(FakeServer, AuthState)> exchange(Reply reply) async {
    storeTokens(access: null, refresh: null);
    final server = FakeServer()
      ..handler = (call) async =>
          call.path == '/api/auth/oauth/exchange' ? reply : null;
    final container = containerFor(server);
    await settled(container);
    await container.read(authProvider.notifier).completeAppSso('code-1', 'v-1');
    return (server, container.read(authProvider));
  }

  test('the code and verifier become a session', () async {
    final (server, auth) = await exchange((200, FakeServer().tokens()));

    expect(
      server.to('/api/auth/oauth/exchange').single.body,
      '{"code":"code-1","verifier":"v-1"}',
    );
    expect(auth.status, AuthStatus.authenticated);
    expect(await stored('refresh_token'), 'refresh-1');
  });

  test('two-factor is asked for before any session', () async {
    final (_, auth) = await exchange((
      200,
      {'mfa_required': true, 'mfa_token': 'challenge'},
    ));

    expect(auth.status, AuthStatus.mfaChallenge);
    expect(await stored('refresh_token'), isNull);
  });
}
