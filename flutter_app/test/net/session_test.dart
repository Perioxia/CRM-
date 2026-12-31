import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/network/platform_api_client.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

import 'fake_server.dart';

void main() {
  late FakeServer server;
  late ProviderContainer container;

  ApiClient api() => container.read(apiClientProvider);

  Future<void> signedIn() async {
    storeTokens();
    container = containerFor(server);
    expect((await settled(container)).status, AuthStatus.authenticated);
    server.calls.clear();
  }

  /// The access token the app holds stops being accepted.
  void expireAccess() => server.validAccess = 'access-expired';

  setUp(() => server = FakeServer());

  group('renewal', () {
    test('concurrent 401s send the refresh token once', () async {
      await signedIn();
      expireAccess();

      final responses = await Future.wait(
          [for (var i = 0; i < 5; i++) api().get<dynamic>('/api/leads/$i')]);

      expect(responses.map((r) => r.statusCode), everyElement(200));
      expect(server.to('/api/auth/refresh'), hasLength(1));
      expect(jsonDecode(server.to('/api/auth/refresh').single.body),
          {'refresh_token': 'refresh-1'});
      expect(await stored('refresh_token'), 'refresh-2');
      expect(await stored('access_token'), 'access-2');
    });

    test('the new refresh token is saved before the retry is sent', () async {
      await signedIn();
      expireAccess();
      String? savedAtRetry;
      server.handler = (call) async {
        if (call.bearer == 'Bearer access-2') {
          savedAtRetry = await stored('refresh_token');
        }
        return null;
      };

      await api().get<dynamic>('/api/leads');

      expect(savedAtRetry, 'refresh-2');
    });

    test('a late 401 reuses the token another request already got', () async {
      await signedIn();
      expireAccess();
      final slow = Completer<void>();
      server.handler = (call) async {
        if (call.path == '/api/slow' && call.bearer == 'Bearer access-1') {
          await slow.future;
          return (401, {'detail': 'Could not validate credentials'});
        }
        return null;
      };

      final late = api().get<dynamic>('/api/slow');
      await api().get<dynamic>('/api/leads');
      slow.complete();

      expect((await late).statusCode, 200);
      expect(server.to('/api/auth/refresh'), hasLength(1));
    });

    test('an upload is re-sent with its body', () async {
      await signedIn();
      expireAccess();

      final response = await api().post<dynamic>('/api/bug-report',
          data: FormData.fromMap({
            'message': 'broken',
            'files': MultipartFile.fromBytes([1, 2, 3], filename: 'a.png'),
          }));

      expect(response.statusCode, 200);
      final sent = server.to('/api/bug-report').toList();
      expect(sent, hasLength(2));
      expect(sent.last.body, contains('broken'));
      expect(sent.last.body, contains('a.png'));
    });

    test('a wrong password does not renew', () async {
      await signedIn();
      server.handler = (call) async => call.path == '/api/auth/login'
          ? (401, {'detail': 'Incorrect email or password'})
          : null;

      await expectLater(
        api().post<dynamic>('/api/auth/login', data: 'x'),
        throwsA(predicate((e) =>
            errorMessage(e!) == 'Incorrect email or password')),
      );
      expect(server.to('/api/auth/refresh'), isEmpty);
    });

    test('a retry that is refused again is not renewed again', () async {
      await signedIn();
      server.handler = (call) async => call.path == '/api/leads'
          ? (401, {'detail': 'Could not validate credentials'})
          : null;

      await expectLater(
          api().get<dynamic>('/api/leads'), throwsA(isA<DioException>()));
      expect(server.to('/api/auth/refresh'), hasLength(1));
      expect(server.to('/api/leads'), hasLength(2));
    });

    test('a refused renewal signs out with a message', () async {
      await signedIn();
      expireAccess();
      server.validRefresh = 'revoked';
      final scope = container.read(dataScopeProvider);

      final errors = await Future.wait([
        for (var i = 0; i < 3; i++)
          api().get<dynamic>('/api/leads/$i').then<Object?>((_) => null,
              onError: (Object e) => e),
      ]);
      await pump();

      expect(errors.map((e) => errorMessage(e!)),
          everyElement(sessionExpiredMessage));
      expect(server.to('/api/auth/refresh'), hasLength(1));
      final state = container.read(authProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.error, sessionExpiredMessage);
      expect(state.user, isNull);
      expect(await stored('access_token'), isNull);
      expect(await stored('refresh_token'), isNull);
      expect(container.read(dataScopeProvider), greaterThan(scope));
    });

    test('a network failure during renewal keeps the session', () async {
      await signedIn();
      expireAccess();
      server.handler = (call) async {
        if (call.path == '/api/auth/refresh') {
          throw const SocketExceptionStandIn();
        }
        return null;
      };

      await expectLater(
        api().get<dynamic>('/api/leads'),
        throwsA(predicate((e) =>
            errorMessage(e!) ==
            'No connection. Check your internet and try again.')),
      );
      await pump();

      expect(container.read(authProvider).status, AuthStatus.authenticated);
      expect(await stored('refresh_token'), 'refresh-1');

      server.handler = null;
      expect((await api().get<dynamic>('/api/leads')).statusCode, 200);
    });

    test('a server error during renewal keeps the session', () async {
      await signedIn();
      expireAccess();
      server.refreshStatus = 502;

      await expectLater(
          api().get<dynamic>('/api/leads'), throwsA(isA<DioException>()));
      await pump();

      expect(container.read(authProvider).status, AuthStatus.authenticated);
      expect(await stored('refresh_token'), 'refresh-1');
    });
  });

  group('startup', () {
    test('an expired access token is renewed', () async {
      storeTokens(access: 'stale');
      container = containerFor(server);

      final state = await settled(container);

      expect(state.status, AuthStatus.authenticated);
      expect(state.user!.email, user['email']);
      expect(server.to('/api/auth/refresh'), hasLength(1));
    });

    test('only an access token, as the old app stored, goes to login',
        () async {
      storeTokens(refresh: null);
      container = containerFor(server);

      final state = await settled(container);
      await pump();

      expect(state.status, AuthStatus.unauthenticated);
      expect(state.error, isNull);
      expect(server.calls, isEmpty);
      expect(await stored('access_token'), isNull);
    });

    test('no network keeps the tokens and can be retried', () async {
      storeTokens();
      server.offline = true;
      container = containerFor(server);

      final offline = await settled(container);
      expect(offline.status, AuthStatus.offline);
      expect(offline.error,
          'No connection. Check your internet and try again.');
      expect(await stored('refresh_token'), 'refresh-1');

      server.offline = false;
      await container.read(authProvider.notifier).retry();
      expect(container.read(authProvider).status, AuthStatus.authenticated);
    });

    test('a refused renewal asks for a new sign-in', () async {
      storeTokens(access: 'stale', refresh: 'revoked');
      container = containerFor(server);

      final state = await settled(container);

      expect(state.status, AuthStatus.unauthenticated);
      expect(state.error, sessionExpiredMessage);
      expect(await stored('refresh_token'), isNull);
    });

    test('a suspended account is told why', () async {
      storeTokens();
      server.handler = (call) async =>
          (403, {'detail': 'Company account is suspended'});
      container = containerFor(server);

      final state = await settled(container);

      expect(state.status, AuthStatus.unauthenticated);
      expect(state.error, 'Company account is suspended');
    });
  });

  group('sign in and out', () {
    test('login stores both tokens', () async {
      storeTokens(access: null, refresh: null);
      container = containerFor(server);
      await settled(container);

      await container.read(authProvider.notifier).login('a+b@c.com', 'p&w');

      expect(container.read(authProvider).status, AuthStatus.authenticated);
      expect(await stored('access_token'), 'access-1');
      expect(await stored('refresh_token'), 'refresh-1');
      expect(server.to('/api/auth/login').single.body,
          'username=a%2Bb%40c.com&password=p%26w');
    });

    test('logout revokes the refresh token and clears everything', () async {
      await signedIn();
      await const SecureStorageProbe().seed();
      var loads = 0;
      final data = FutureProvider<int>((ref) async {
        ref.watch(apiClientProvider);
        return ++loads;
      });
      container.listen(data, (_, _) {});
      await pump();

      await container.read(authProvider.notifier).logout();
      await pump();

      expect(jsonDecode(server.to('/api/auth/logout').single.body),
          {'refresh_token': 'refresh-1'});
      final state = container.read(authProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.user, isNull);
      expect(state.error, isNull);
      for (final key in [
        'access_token',
        'refresh_token',
        'active_team_id',
        'platform_access_token',
      ]) {
        expect(await stored(key), isNull, reason: key);
      }
      expect(await stored('pref_locale'), 'hi');
      expect(loads, 2);
    });

    test('logout without a network still signs out, and says so', () async {
      await signedIn();
      server.offline = true;

      await container.read(authProvider.notifier).logout();

      final state = container.read(authProvider);
      expect(state.status, AuthStatus.unauthenticated);
      expect(state.error, contains('could not be reached'));
      expect(await stored('refresh_token'), isNull);
    });

    test('a request from the previous user is not replayed as the next one',
        () async {
      await signedIn();
      final slow = Completer<void>();
      server.handler = (call) async {
        if (call.path != '/api/slow') return null;
        await slow.future;
        return (401, {'detail': 'Could not validate credentials'});
      };
      final old = api()
          .post<dynamic>('/api/slow')
          .then<Object?>((_) => null, onError: (Object e) => e);
      await pump();

      await container.read(authProvider.notifier).logout();
      await container.read(authProvider.notifier).login('other@c.com', 'pw');
      slow.complete();

      expect(await old, isA<DioException>());
      expect(server.to('/api/slow'), hasLength(1));
      expect(server.to('/api/auth/refresh'), isEmpty);
    });
  });

  test('a refused platform token is dropped, not renewed', () async {
    await signedIn();
    await const SecureStorageProbe().seed();
    server.handler = (call) async => call.path.startsWith('/api/platform/')
        ? (401, {'detail': 'Invalid credentials'})
        : null;
    expect(await container.read(platformTokenPresentProvider.future), isTrue);

    await expectLater(
      container
          .read(platformApiClientProvider)
          .get<dynamic>('/api/platform/plans'),
      throwsA(predicate(
          (e) => errorMessage(e!) == platformSessionExpiredMessage)),
    );

    expect(await container.read(platformTokenPresentProvider.future), isFalse);
    expect(await stored('platform_access_token'), isNull);
    expect(server.to('/api/auth/refresh'), isEmpty);
    expect(container.read(authProvider).status, AuthStatus.authenticated);
  });
}
