import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/catalog_routes.dart';
import 'package:perioxia_crm/core/router/routes/commerce_web_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/share.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';

import '../catalog/harness.dart';
import '../ui/fixtures.dart';

export '../catalog/harness.dart'
    show CatalogServer, enabled, inDialog, tapOn, type, field;

dynamic sample(String name) =>
    jsonDecode(File('test/commerce/fixtures/$name.json').readAsStringSync());

class RecordingSharer extends Sharer {
  final texts = <String>[];
  final shared = <(String, String, String)>[];

  @override
  Future<void> pdf(Uint8List bytes, String filename, Rect? origin) async {}

  @override
  Future<void> text(String text, Rect? origin) async => texts.add(text);

  @override
  Future<void> file(
    Uint8List bytes,
    String filename,
    String mimeType,
    Rect? origin,
  ) async => shared.add((filename, mimeType, utf8.decode(bytes)));
}

Future<GoRouter> pumpAt(
  WidgetTester tester,
  CatalogServer server,
  AppRole role,
  String path, {
  RecordingSharer? sharer,
  List<RouteBase> extraRoutes = const [],
  Locale locale = const Locale('en'),
  ThemeData? theme,
  Size size = const Size(420, 2000),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FlutterSecureStorage.setMockInitialValues({
    'access_token': 'access',
    'refresh_token': 'refresh',
  });
  final router = GoRouter(
    initialLocation: path,
    routes: [...catalogRoutes, ...commerceWebRoutes, ...extraRoutes],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(server),
        authProvider.overrideWith(() => FixedAuth(signedIn(role))),
        sharerProvider.overrideWithValue(sharer ?? RecordingSharer()),
        pdfSharerProvider.overrideWithValue((bytes, name, origin) async {}),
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
  await tester.pumpAndSettle();
  return router;
}
