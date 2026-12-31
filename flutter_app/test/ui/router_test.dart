import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/app.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/app_router.dart';
import 'package:perioxia_crm/core/router/not_found_screen.dart';
import 'package:perioxia_crm/core/router/offline_screen.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/more/presentation/more_screen.dart';
import 'package:perioxia_crm/features/notifications/providers/notifications_provider.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_screen.dart';
import 'package:perioxia_crm/main.dart';

import 'fixtures.dart';

/// Screens behind the router load from a server that has nothing.
class _EmptyServer implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async => ResponseBody.fromString(
    '{"detail":"Not found"}',
    404,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

Future<ProviderContainer> _pumpApp(WidgetTester tester, FixedAuth auth) async {
  FlutterSecureStorage.setMockInitialValues({});
  final container = ProviderContainer(
    retry: noRetry,
    overrides: [
      authProvider.overrideWith(() => auth),
      unreadCountProvider.overrideWith((ref) => 3),
      httpAdapterProvider.overrideWithValue(_EmptyServer()),
    ],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const PerioxiaCRM()),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _go(
  WidgetTester tester,
  ProviderContainer container,
  String path,
) async {
  container.read(appRouterProvider).go(path);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('bad ids and unknown paths show not-found', (tester) async {
    final container = await _pumpApp(
      tester,
      FixedAuth(signedIn(AppRole.admin)),
    );
    for (final path in ['/admin-users/abc', '/admin-teams/-1', '/nope/1']) {
      await _go(tester, container, '/more');
      await _go(tester, container, path);
      expect(find.byType(NotFoundScreen), findsOneWidget, reason: path);
    }
  });

  testWidgets('the offline screen offers a retry', (tester) async {
    final auth = FixedAuth(const AuthState(status: AuthStatus.offline));
    await _pumpApp(tester, auth);
    expect(find.byType(OfflineScreen), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(auth.retries, 1);
  });

  for (final role in AppRole.values) {
    testWidgets('More and Settings fit a small phone in Hindi, dark: $role', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      final container = await _pumpApp(tester, FixedAuth(signedIn(role)));
      await container.read(localeProvider.notifier).select(const Locale('hi'));
      await container.read(themeModeProvider.notifier).select(ThemeMode.dark);
      await _go(tester, container, '/more');
      expect(find.byType(MoreScreen), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text(translate('hi', 'Sign Out')),
        300,
        scrollable: find.descendant(
          of: find.byType(MoreScreen),
          matching: find.byType(Scrollable),
        ),
      );
      await _go(tester, container, '/settings');
      expect(find.byType(SettingsScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await container.read(localeProvider.notifier).select(const Locale('en'));
    });
  }
}
