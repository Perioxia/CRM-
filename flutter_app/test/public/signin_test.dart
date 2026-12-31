import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/app.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/app_router.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/presentation/accept_invite_screen.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/auth/sso.dart';
import 'package:perioxia_crm/features/chat/chat_socket.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_attachment_viewer.dart';

import '../inbox/helpers.dart';
import '../net/fake_server.dart';
import '../ui/fixtures.dart';

Widget _app(Widget home, FakeApi api, {Locale locale = const Locale('en')}) =>
    ProviderScope(
      retry: (_, _) => null,
      overrides: [httpAdapterProvider.overrideWithValue(api)],
      child: MaterialApp(
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );

Future<ProviderContainer> _pumpApp(
  WidgetTester tester,
  FakeApi api,
  AuthState auth, {
  bool small = false,
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  if (small) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(api),
        authProvider.overrideWith(() => SwitchableAuth(auth)),
        chatSocketOverride,
      ],
      child: const PerioxiaCRM(),
    ),
  );
  await settle(tester);
  return ProviderScope.containerOf(tester.element(find.byType(PerioxiaCRM)));
}

final chatSocketOverride = chatSocketConnectorProvider.overrideWithValue(
  Sockets().connect,
);

void main() {
  test('the provider flow is read from where the server sends it', () {
    SsoOutcome? at(String path) =>
        ssoOutcome(Uri.parse('https://crm.perioxia.com$path'));
    expect(at('/login?oauth=success'), isA<SsoSignedIn>());
    expect(
      (at('/login?mfa_required=1&mfa_token=m') as SsoNeedsCode).mfaToken,
      'm',
    );
    expect(
      (at(
        '/login?mfa_setup_required=1&setup_token=s',
      ) as SsoNeedsSetup).setupToken,
      's',
    );
    expect(
      (at('/login?oauth_error=disabled') as SsoFailed).message,
      'This account is disabled.',
    );
    expect(at('/login'), isNull);
    expect(at('/api/auth/oauth/microsoft/callback?code=1'), isNull);
  });

  test('public pages open for anyone, signed in or not', () {
    const signedOut = AuthState(status: AuthStatus.unauthenticated);
    for (final path in [
      '/f/a',
      '/w/a',
      '/c/a',
      '/book/a',
      '/p/quote/a',
      '/p/invoice/a',
      '/p/pay/a',
      '/privacy',
      '/about',
    ]) {
      expect(authRedirect(signedOut, path), isNull, reason: path);
      for (final role in AppRole.values) {
        expect(authRedirect(signedIn(role), path), isNull, reason: path);
      }
    }
    expect(authRedirect(signedOut, '/products'), '/login');
    expect(authRedirect(signedOut, '/login/sso'), isNull);
  });

  test('a provider sign-in takes over its tokens', () async {
    final server = FakeServer();
    storeTokens(access: null, refresh: null);
    final container = containerFor(server);
    await settled(container);
    await container
        .read(authProvider.notifier)
        .completeSso(access: 'access-1', refresh: 'refresh-1');
    expect(container.read(authProvider).status, AuthStatus.authenticated);
    expect(await stored('refresh_token'), 'refresh-1');
    expect(server.to('/api/auth/me').single.bearer, 'Bearer access-1');

    container.read(authProvider.notifier).ssoChallenge(mfaToken: 'm');
    expect(container.read(authProvider).status, AuthStatus.mfaChallenge);
  });

  testWidgets('the login page offers what the web offers', (tester) async {
    final api = FakeApi()
      ..ok('GET /api/auth/oauth/providers', {
        'google': true,
        'microsoft': true,
      });
    await _pumpApp(
      tester,
      api,
      const AuthState(status: AuthStatus.unauthenticated),
      small: true,
    );
    await tester.ensureVisible(find.text('Company SSO'));
    await tester.pump();
    expect(find.text('Continue with Microsoft'), findsOneWidget);
    expect(
      find.textContaining('Google sign-in works on the website'),
      findsOneWidget,
    );

    await tester.tap(find.text('Company SSO'));
    await settle(tester);
    expect(
      find.text('Enter your company code to use company SSO.'),
      findsOneWidget,
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Company code'),
      'abc',
    );
    await tester.ensureVisible(find.text('Company SSO'));
    await tester.pump();
    await tester.tap(find.text('Company SSO'));
    await settle(tester);
    expect(api.requests.last.path, '/api/auth/saml/ABC/start');
    expect(find.text('Not found'), findsOneWidget);
  });

  testWidgets('an invitation can keep the emailed password', (tester) async {
    final api = FakeApi()
      ..ok('POST /api/auth/accept-invite/tok', {
        'user': {'email': 'a@b.co'},
      });
    await tester.pumpWidget(_app(const AcceptInviteScreen(token: 'tok'), api));
    await tester.tap(find.text('Use the password from my invitation email'));
    await settle(tester);
    expect(api.requests.single.json, {'password': ''});
    expect(find.text('Invitation accepted'), findsOneWidget);
  });

  testWidgets('a used invitation says it is already accepted', (tester) async {
    final api = FakeApi()
      ..on(
        'POST /api/auth/accept-invite/tok',
        (_) => (400, {'detail': 'Invite has already been accepted'}),
      );
    await tester.pumpWidget(_app(const AcceptInviteScreen(token: 'tok'), api));
    await tester.tap(find.text('Use the password from my invitation email'));
    await settle(tester);
    expect(find.text('Go to login'), findsOneWidget);
  });

  testWidgets('the menu counts what the web sidebar counts', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApi()
      ..ok('GET /api/leads', {'items': <Object>[], 'total': 4})
      ..ok('GET /api/meetings/summary', {'overdue': 3})
      ..ok('GET /api/whatsapp/threads', {'items': <Object>[], 'total': 7});
    final container = await _pumpApp(tester, api, signedIn(AppRole.manager));
    container.read(appRouterProvider).go('/more');
    await settle(tester);
    for (final (label, count) in [
      ('Unassigned Pool', '4'),
      ('Appointments', '3'),
      ('Conversations', '7'),
    ]) {
      expect(
        find.descendant(
          of: find.widgetWithText(ListTile, label),
          matching: find.text(count),
        ),
        findsOneWidget,
        reason: label,
      );
    }
    final pool = api
        .to('GET /api/leads')
        .firstWhere((r) => r.uri.queryParameters['unassigned'] == 'true');
    expect(pool.uri.queryParameters['limit'], '1');
  });

  testWidgets('a sandbox sign-in is labelled', (tester) async {
    final api = FakeApi()
      ..ok('GET /api/auth/me', {
        'id': 1,
        'email': 'a@b.co',
        'full_name': 'A',
        'role': 'admin',
        'company_id': 1,
        'is_sandbox': true,
      });
    await _pumpApp(tester, api, signedIn(AppRole.admin), small: true);
    expect(
      find.text('Sandbox — changes do not affect production.'),
      findsOneWidget,
    );
  });

  testWidgets('a clip the phone cannot play says so', (tester) async {
    await tester.pumpWidget(
      _app(
        ChatAttachmentViewer(
          url: Uri.parse('https://example.com/a.weba'),
          category: 'audio',
          title: 'a.weba',
        ),
        FakeApi(),
      ),
    );
    await settle(tester);
    expect(
      find.text('This file cannot be played here. Download it instead.'),
      findsOneWidget,
    );
    expect(find.byTooltip('Download'), findsOneWidget);
  });
}
