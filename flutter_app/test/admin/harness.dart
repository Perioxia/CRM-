import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/main.dart';

import '../ui/fixtures.dart';

dynamic fixture(String name) =>
    jsonDecode(File('test/admin/fixtures/$name.json').readAsStringSync());

typedef Sent = ({String method, String path, String query, Object? body});

/// Answers by path from [routes] (values are JSON bodies) and records what the
/// app sent.
class AdminServer implements HttpClientAdapter {
  AdminServer([Map<String, Object?>? routes]) : routes = {...?routes};

  final Map<String, Object?> routes;

  /// Bodies of writes that answer with something the app reads.
  final replies = <String, Object?>{};
  final sent = <Sent>[];

  /// Paths that fail with this status and `detail`.
  final failures = <String, (int, String)>{};

  /// Set to hold every request until it completes.
  Completer<void>? gate;

  Iterable<Sent> get writes => sent.where((call) => call.method != 'GET');

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    final path = options.uri.path;
    sent.add((
      method: options.method,
      path: path,
      query: options.uri.query,
      body: bytes.isEmpty ? null : jsonDecode(utf8.decode(bytes)),
    ));
    await gate?.future;
    final (status, body) = switch (failures[path]) {
      (final status, final detail) => (status, {'detail': detail}),
      null when options.method != 'GET' => (
        200,
        replies[path] ?? {'message': 'Done', 'email_sent': true},
      ),
      null when routes.containsKey(path) => (200, routes[path]),
      null => (404, {'detail': 'No route for $path'}),
    };
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void storeSession() => FlutterSecureStorage.setMockInitialValues({
  'access_token': 'access',
  'refresh_token': 'refresh',
  'platform_access_token': 'platform',
  'active_team_id': '1',
});

ProviderContainer adminContainer(AdminServer server) {
  storeSession();
  return ProviderContainer.test(
    overrides: [httpAdapterProvider.overrideWithValue(server)],
    retry: noRetry,
  );
}

/// Shows [screen] pushed over an empty home, on a 360x640 phone with large
/// text, so any overflow fails the test.
Future<ProviderContainer> pumpScreen(
  WidgetTester tester,
  Widget screen,
  AdminServer server, {
  AppRole role = AppRole.admin,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  bool settle = true,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  storeSession();

  final container = ProviderContainer(
    retry: noRetry,
    overrides: [
      httpAdapterProvider.overrideWithValue(server),
      authProvider.overrideWith(() => FixedAuth(signedIn(role))),
    ],
  );
  addTearDown(container.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(path: '/screen', builder: (_, _) => screen),
      GoRoute(
        path: '/:section',
        builder: (_, state) => Scaffold(body: Text('at ${state.uri.path}')),
        routes: [
          GoRoute(
            path: ':id',
            builder: (_, state) => Scaffold(body: Text('at ${state.uri.path}')),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: theme ?? AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
      ),
    ),
  );
  unawaited(router.push('/screen'));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  return container;
}

/// Scrolls until [finder] is on screen, then taps it.
Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      120,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}
