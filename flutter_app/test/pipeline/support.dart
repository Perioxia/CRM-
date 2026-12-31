import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/router/routes/pipeline_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';

import '../net/fake_server.dart';
import '../ui/fixtures.dart';

Map<String, dynamic> fixture(String name) =>
    jsonDecode(File('test/pipeline/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

class Request {
  Request(this.method, this.uri, this.body);

  final String method;
  final Uri uri;
  final String body;

  Map<String, dynamic> get json => jsonDecode(body) as Map<String, dynamic>;
}

/// Answers `METHOD /path` from [routes]; anything else is a 404.
class Server extends FakeServer {
  Server() {
    handler = (call) async =>
        routes['${call.method} ${call.path}'] ?? (404, {'detail': 'Not found'});
    ok('GET /api/clients/1', {'id': 1, 'name': 'Sahyadri Clinic'});
    ok('GET /api/clients/4', {'id': 4, 'name': 'Neel Motors'});
  }

  final routes = <String, Reply>{};
  final requests = <Request>[];
  final shared = <String>[];

  void ok(String route, Object? body) => routes[route] = (200, body);

  void deals() {
    ok('GET /api/deals/pipelines', fixture('pipelines'));
    ok('GET /api/deals/board', fixture('board'));
    ok('GET /api/deals/stages', fixture('stages'));
    ok('GET /api/deals', fixture('deals'));
    ok('GET /api/deals/1', fixture('deal'));
    ok('GET /api/deals/1/score', fixture('score'));
    ok('GET /api/deals/1/prediction', fixture('prediction'));
    ok('GET /api/timeline/deal/1', fixture('timeline'));
    ok('GET /api/quotes', fixture('quotes'));
    ok('GET /api/custom-fields', {'items': <Object>[], 'total': 0});
  }

  /// Requests that change something.
  List<Request> get writes =>
      requests.where((request) => request.method != 'GET').toList();

  Request last(String method, String path) => requests.lastWhere(
    (request) => request.method == method && request.uri.path == path,
  );

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    await for (final chunk
        in requestStream ?? const Stream<Uint8List>.empty()) {
      bytes.addAll(chunk);
    }
    requests.add(Request(options.method, options.uri, utf8.decode(bytes)));
    return super.fetch(
      options,
      Stream.value(Uint8List.fromList(bytes)),
      cancelFuture,
    );
  }
}

/// The pipeline routes under a bottom bar the height of the app's. The other
/// areas' routes are stand-ins, so these tests do not depend on their screens.
GoRouter _router() {
  GoRoute stub(String path) => GoRoute(
    path: path,
    builder: (_, _) => Scaffold(body: Text(path)),
  );
  return GoRouter(
    initialLocation: '/start',
    routes: [
      ShellRoute(
        builder: (_, _, child) => Scaffold(
          body: child,
          bottomNavigationBar: NavigationBar(
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
            ],
          ),
        ),
        routes: [
          ...pipelineRoutes,
          stub('/start'),
          stub('/clients/:id'),
          stub('/invoices/:id'),
        ],
      ),
    ],
  );
}

late GoRouter router;

class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeMode: ref.watch(themeModeProvider),
    locale: ref.watch(localeProvider),
    supportedLocales: supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: router,
  );
}

Future<ProviderContainer> pumpApp(
  WidgetTester tester,
  Server server,
  AppRole role,
  String path,
) async {
  FlutterSecureStorage.setMockInitialValues({'access_token': 'access-1'});
  router = _router();
  final container = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      authProvider.overrideWith(() => FixedAuth(signedIn(role))),
      httpAdapterProvider.overrideWithValue(server),
      pdfSharerProvider.overrideWithValue(
        (bytes, name, origin) async => server.shared.add(name),
      ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const _App()),
  );
  await settle(tester);
  router.go(path);
  await settle(tester);
  return container;
}

/// Settles animations and also the requests that show no spinner.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// A tall screen, so that long detail pages are built in full.
void tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(420, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await settle(tester);
  await tester.tap(finder);
  await settle(tester);
}

Finder button(String label) => find.ancestor(
  of: find.text(label),
  matching: find.byWidgetPredicate((widget) => widget is ButtonStyleButton),
);

Finder field(String label) => find.widgetWithText(TextFormField, label);
