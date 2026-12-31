import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

import '../net/fake_server.dart';
import '../ui/fixtures.dart';
import 'fixtures.dart';

/// [FakeServer] that also keeps each request's full address.
class SalesServer extends FakeServer {
  final uris = <Uri>[];

  /// Answers by `METHOD /path`. Anything else is an empty success.
  final routes = <String, FutureOr<Reply> Function(Call call)>{};

  SalesServer() {
    handler = (call) async =>
        await routes['${call.method} ${call.path}']?.call(call);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    uris.add(options.uri);
    return super.fetch(options, requestStream, cancelFuture);
  }

  void get(String path, Object? body, [int status = 200]) =>
      routes['GET $path'] = (_) => (status, body);

  /// Queries sent to [path], oldest first.
  List<Map<String, String>> queries(String path) => [
    for (final uri in uris)
      if (uri.path == path) uri.queryParameters,
  ];

  /// Requests that change something.
  List<Call> get writes => [
    for (final call in calls)
      if (call.method != 'GET') call,
  ];

  Map<String, dynamic> sent(Call call) =>
      jsonDecode(call.body) as Map<String, dynamic>;
}

/// A server holding the captured records of sales user 3, lead 2 and client 1.
SalesServer salesServer() {
  final server = SalesServer();
  const empty = {'items': <Object>[], 'total': 0};
  server
    ..get('/api/onboarding/status', {'complete': true, 'steps': <Object>[]})
    ..get('/api/teams/mine', {
      'teams': [
        {'id': 1, 'name': 'QA Alpha'},
      ],
      'active_team_id': 1,
    })
    // The fixtures hold two rows each, so the totals are cut to match.
    ..get('/api/leads', {...fixture('leads'), 'total': 2})
    ..get('/api/leads/2', fixture('lead_detail'))
    ..get('/api/leads/2/score', fixture('lead_score'))
    ..get('/api/leads/duplicates', empty)
    ..get('/api/leads/team-members', fixture('team_members'))
    ..get('/api/leads/trash', fixture('lead_trash'))
    ..get('/api/leads/dashboard', fixture('leads_dashboard'))
    ..get('/api/clients', {...fixture('clients'), 'total': 2})
    ..get('/api/clients/1', fixture('client_detail'))
    ..get('/api/clients/1/churn', fixture('client_churn'))
    ..get('/api/accounts', {
      'items': [
        {'id': 1, 'name': 'Sahyadri Hospitals'},
        {'id': 3, 'name': 'Blue Lotus Interiors'},
      ],
      'total': 2,
    })
    ..get('/api/tasks/list', fixture('tasks_list'))
    ..get('/api/follow-ups', fixture('follow_ups'))
    ..get('/api/timeline/lead/2', fixture('timeline'))
    ..get('/api/timeline/client/1', empty)
    ..get('/api/calls', fixture('calls'))
    ..get('/api/meetings', fixture('meetings'))
    ..get('/api/emails', fixture('emails'))
    ..get('/api/whatsapp/messages', fixture('whatsapp'))
    ..get('/api/import/last', {'batch': null})
    ..get('/api/import/sheets', {'url': null, 'last_synced_at': null})
    ..get('/api/custom-fields', empty)
    ..get('/api/mailbox', {'connected': false, 'email': null})
    ..get('/api/calendar', {'connected': false, 'email': null});
  return server;
}

class _Signed extends AuthNotifier {
  _Signed(this.role);

  final AppRole role;

  @override
  AuthState build() => AuthState(
    status: AuthStatus.authenticated,
    user: User(
      id: 3,
      email: 'qa@manualtest.local',
      fullName: userFor(role).fullName,
      role: role.name,
      companyId: 1,
    ),
  );
}

/// Shows [screen] on a small phone with large text. Other paths render as
/// their own address, so navigation can be asserted.
Future<ProviderContainer> pumpScreen(
  WidgetTester tester,
  SalesServer server,
  Widget screen, {
  AppRole role = AppRole.sales,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  bool settle = true,
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  storeTokens();

  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      httpAdapterProvider.overrideWithValue(server),
      authProvider.overrideWith(() => _Signed(role)),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => screen),
      for (final path in [
        '/leads',
        '/leads/unassigned',
        '/leads/trash',
        '/leads/:id',
        '/clients/:id',
        '/invoices/:id',
        '/tasks',
        '/notifications',
        '/conversations/thread',
      ])
        GoRoute(
          path: path,
          builder: (_, state) => Scaffold(body: Text('page ${state.uri.path}')),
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
  if (settle) await tester.pumpAndSettle();
  return container;
}

/// Scrolls the page until [finder] is on screen, then taps it.
Future<void> tapInPage(WidgetTester tester, Finder finder) async {
  await showInPage(tester, finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> showInPage(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
      maxScrolls: 60,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}
