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
import 'package:perioxia_crm/core/router/routes/catalog_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/share.dart';

import '../ui/fixtures.dart';

dynamic fixture(String name) =>
    jsonDecode(File('test/catalog/fixtures/$name.json').readAsStringSync());

class Request {
  Request(this.method, this.uri, this.body);

  final String method;
  final Uri uri;
  final String body;

  String get path => uri.path;
  Map<String, String> get query => uri.queryParameters;
  dynamic get json => jsonDecode(body);
}

typedef Reply = (int, Object?);

/// Serves the captured responses; a test replaces single paths as it needs.
class CatalogServer implements HttpClientAdapter {
  final requests = <Request>[];

  /// Keyed by `METHOD /path`.
  final replies = <String, FutureOr<Reply> Function(Request)>{};

  Iterable<Request> sent(String method, String path) =>
      requests.where((r) => r.method == method && r.path == path);

  Iterable<Request> get writes => requests.where((r) => r.method != 'GET');

  void on(String key, Object? body, [int status = 200]) =>
      replies[key] = (_) => (status, body);

  static const _gets = {
    '/api/products': 'products',
    '/api/products/1': 'product',
    '/api/inventory': 'inventory',
    '/api/clients': 'clients',
    '/api/quotes/defaults': 'order_defaults',
    '/api/price-books': 'price_books',
    '/api/price-books/1': 'price_book',
    '/api/invoices': 'invoices',
    '/api/invoices/1': 'invoice',
    '/api/invoices/1/accounting': 'accounting',
    '/api/manager/invoices': 'manager_invoices',
    '/api/purchase/dashboard': 'purchase_dashboard',
    '/api/purchase/sales': 'purchase_sales',
    '/api/purchase/sales/1': 'purchase_sale',
    '/api/purchase/invoices': 'purchase_invoices',
    '/api/purchase/invoices/1': 'purchase_invoice',
    '/api/purchase/monitoring': 'purchase_monitoring',
    '/api/ledgers': 'ledgers',
    '/api/ledgers/stock_register': 'ledger',
  };

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[
      if (requestStream != null)
        await for (final chunk in requestStream) ...chunk,
    ];
    final request = Request(options.method, options.uri, utf8.decode(bytes));
    requests.add(request);
    final custom = replies['${request.method} ${request.path}'];
    final name = _gets[request.path];
    final (status, body) = custom != null
        ? await custom(request)
        : request.method == 'GET' && name != null
        ? (200, _page(fixture(name), request) as Object?)
        : (404, {'detail': 'Not found'} as Object?);
    if (body is Uint8List) return ResponseBody.fromBytes(body, status);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  /// The samples were cut to a few rows, so a paged list ends with them.
  dynamic _page(dynamic body, Request request) {
    final skip = int.tryParse(request.query['skip'] ?? '');
    if (skip == null) return body;
    final key = const [
      'items',
      'sales',
      'invoices',
    ].firstWhere((key) => body[key] is List);
    final rows = body[key] as List;
    return {
      ...body as Map<String, dynamic>,
      key: rows.skip(skip).toList(),
      'total': rows.length,
    };
  }

  @override
  void close({bool force = false}) {}
}

class FakeSharer extends Sharer {
  final files = <(String, int)>[];
  final texts = <String>[];

  @override
  Future<void> pdf(Uint8List bytes, String filename, Rect? origin) async =>
      files.add((filename, bytes.length));

  @override
  Future<void> text(String text, Rect? origin) async => texts.add(text);
}

Future<GoRouter> open(
  WidgetTester tester,
  CatalogServer server,
  AppRole role,
  String path, {
  FakeSharer? sharer,
  Locale locale = const Locale('en'),
  ThemeData? theme,
  bool settle = true,
  Size size = const Size(420, 2000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FlutterSecureStorage.setMockInitialValues({
    'access_token': 'access',
    'refresh_token': 'refresh',
  });
  final router = GoRouter(initialLocation: path, routes: catalogRoutes);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(server),
        authProvider.overrideWith(() => FixedAuth(signedIn(role))),
        sharerProvider.overrideWithValue(sharer ?? FakeSharer()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: theme ?? AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return router;
}

/// Scrolls [finder] into view if it is off screen, taps it and settles.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

/// The text field with [label].
Finder field(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(TextField));

Future<void> type(WidgetTester tester, String label, String value) async {
  await tester.ensureVisible(field(label).first);
  await tester.enterText(field(label).first, value);
  await tester.pumpAndSettle();
}

/// The button of an open dialog.
Finder inDialog(String text) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

bool enabled(WidgetTester tester, String text) => tester
    .widget<ButtonStyleButton>(
      find
          .ancestor(
            of: find.text(text),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          )
          .first,
    )
    .enabled;
