import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

class Call {
  Call(this.method, this.path, this.headers, this.body);

  final String method;
  final String path;
  final Map<String, dynamic> headers;
  final String body;

  String? get bearer => headers['Authorization'] as String?;
  String? get team => headers['X-Team-Id'] as String?;
}

typedef Reply = (int status, Object? body);

/// Mimics the backend's token rotation: a refresh token works exactly once.
class FakeServer implements HttpClientAdapter {
  String validAccess = 'access-1';
  String validRefresh = 'refresh-1';
  int generation = 1;
  bool offline = false;
  int? refreshStatus;
  final calls = <Call>[];

  /// Overrides the default answer for a path; return null to fall through.
  Future<Reply?> Function(Call call)? handler;

  Iterable<Call> to(String path) => calls.where((c) => c.path == path);

  @override
  Future<ResponseBody> fetch(RequestOptions options,
      Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    final call = Call(options.method, options.uri.path,
        Map.of(options.headers), utf8.decode(bytes, allowMalformed: true));
    calls.add(call);
    if (offline) throw const SocketExceptionStandIn();
    final (status, body) = await handler?.call(call) ?? _answer(call);
    return ResponseBody.fromString(jsonEncode(body), status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  Reply _answer(Call call) {
    if (call.path == '/api/auth/refresh') {
      if (refreshStatus != null) return (refreshStatus!, {'detail': 'nope'});
      final sent = (jsonDecode(call.body) as Map)['refresh_token'];
      if (sent != validRefresh) return (401, {'detail': 'Invalid refresh token'});
      generation++;
      validAccess = 'access-$generation';
      validRefresh = 'refresh-$generation';
      return (200, tokens());
    }
    if (call.path == '/api/auth/login') return (200, tokens());
    if (call.path == '/api/auth/logout') return (200, {'message': 'bye'});
    if (call.bearer != 'Bearer $validAccess') {
      return (401, {'detail': 'Could not validate credentials'});
    }
    if (call.path == '/api/auth/me') return (200, user);
    return (200, {'ok': true});
  }

  Map<String, Object?> tokens() => {
        'access_token': validAccess,
        'refresh_token': validRefresh,
        'token_type': 'bearer',
        'user': user,
      };

  @override
  void close({bool force = false}) {}
}

class SocketExceptionStandIn implements SocketException {
  const SocketExceptionStandIn();

  @override
  String get message => 'offline';

  @override
  InternetAddress? get address => null;

  @override
  OSError? get osError => null;

  @override
  int? get port => null;
}

const user = {
  'id': 3,
  'email': 'qa-sales@manualtest.local',
  'full_name': 'QA Sales',
  'role': 'sales',
  'company_id': 1,
};

void storeTokens({String? access = 'access-1', String? refresh = 'refresh-1'}) {
  FlutterSecureStorage.setMockInitialValues({
    'access_token': ?access,
    'refresh_token': ?refresh,
  });
}

Future<String?> stored(String key) => const FlutterSecureStorage().read(key: key);

ProviderContainer containerFor(FakeServer server) => ProviderContainer.test(
      overrides: [httpAdapterProvider.overrideWithValue(server)],
      retry: (_, _) => null,
    );

/// The auth state once the current startup or sign-in step has finished.
Future<AuthState> settled(ProviderContainer container) {
  final done = Completer<AuthState>();
  late final ProviderSubscription<AuthState> sub;
  sub = container.listen(authProvider, (_, next) {
    if (next.status != AuthStatus.initial &&
        next.status != AuthStatus.loading &&
        !done.isCompleted) {
      done.complete(next);
    }
  }, fireImmediately: true);
  return done.future.whenComplete(() => sub.close());
}

Future<void> pump() => pumpEventQueue();

/// Per-user values that signing out must remove, plus one device preference.
class SecureStorageProbe {
  const SecureStorageProbe();

  Future<void> seed() async {
    const storage = FlutterSecureStorage();
    await storage.write(key: 'active_team_id', value: '1');
    await storage.write(key: 'platform_access_token', value: 'platform');
    await storage.write(key: 'pref_locale', value: 'hi');
  }
}
