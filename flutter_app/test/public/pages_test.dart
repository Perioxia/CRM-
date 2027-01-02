import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/public_web_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/public/open_page_button.dart';
import 'package:perioxia_crm/features/public/public_document_screen.dart';
import 'package:perioxia_crm/features/public/public_links.dart';
import 'package:perioxia_crm/features/public/public_repository.dart';

import '../inbox/helpers.dart';
import '../ui/fixtures.dart';

Map<String, dynamic> sample(String name) =>
    jsonDecode(File('test/public/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

const _info = {'headline': 'Tell us about the job', 'company_name': 'Acme'};

Future<void> open(
  WidgetTester tester,
  FakeApi api,
  String location, {
  bool small = false,
  Locale locale = const Locale('en'),
  List<Uri>? launched,
  AuthState auth = const AuthState(status: AuthStatus.unauthenticated),
}) async {
  FlutterSecureStorage.setMockInitialValues({});
  if (small) {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  final router = GoRouter(initialLocation: location, routes: publicWebRoutes);
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(api),
        authProvider.overrideWith(() => FixedAuth(auth)),
        paymentPageOpenerProvider.overrideWithValue((url) async {
          launched?.add(url);
          return true;
        }),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(small ? 1.3 : 1)),
          child: child!,
        ),
      ),
    ),
  );
  await settle(tester);
}

Future<void> fill(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextFormField, label);
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

Future<void> press(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  test('real portal responses parse', () {
    final quote = PublicDocument.fromJson(sample('quote'), quote: true);
    expect(quote.number, 'QUO-654325C0');
    expect(quote.total, 236);
    expect(quote.items.single.quantity, 2);
    final invoice = PublicDocument.fromJson(sample('invoice'), quote: false);
    expect(invoice.status, 'Paid');
    expect(invoice.payable, isFalse);
  });

  test('a renamed key fails instead of showing blanks', () {
    final renamed = sample('invoice')..remove('total');
    expect(
      () => PublicDocument.fromJson(renamed, quote: false),
      throwsFormatException,
    );
  });

  test('only our customer pages open in the app', () {
    expect(customerPageLocation('https://crm.perioxia.com/f/a'), '/f/a');
    expect(customerPageLocation('/p/pay/abc'), '/p/pay/abc');
    expect(customerPageLocation('https://example.com/f/a'), isNull);
    expect(customerPageLocation('https://crm.perioxia.com/products'), isNull);
    expect(customerPageLocation('whsec_123'), isNull);
  });

  testWidgets('a customer link staff share can be opened', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: Column(
              children: [
                OpenPageButton('https://crm.perioxia.com/f/s1'),
                OpenPageButton('whsec_123'),
              ],
            ),
          ),
        ),
        GoRoute(path: '/f/:slug', builder: (_, _) => const Text('the form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    expect(find.byTooltip('Open page'), findsOneWidget);
    await tester.tap(find.byTooltip('Open page'));
    await settle(tester);
    expect(find.text('the form'), findsOneWidget);
  });

  for (final (path, endpoint, extra, button, done) in [
    (
      '/f/s1',
      '/api/public/forms/s1',
      {'company': '', 'service_type': '', 'notes': ''},
      'Submit',
      'We received your details and will be in touch.',
    ),
    (
      '/w/s1',
      '/api/public/widget/s1',
      {'message': ''},
      'Send',
      'We received your message and will be in touch.',
    ),
  ]) {
    testWidgets('$path sends what the web form sends', (tester) async {
      final api = FakeApi()
        ..ok('GET $endpoint', _info)
        ..ok('POST $endpoint/submit', {'ok': true})
        ..ok('POST $endpoint', {'ok': true});
      await open(tester, api, path, small: true);
      expect(find.text('Tell us about the job'), findsOneWidget);
      await fill(tester, 'Name *', ' Asha ');
      await fill(tester, 'Phone', '9800000000');
      await press(tester, find.text(button));
      final sent = api.requests.last;
      expect(sent.method, 'POST');
      expect(sent.path, path.startsWith('/w') ? endpoint : '$endpoint/submit');
      expect(sent.json, {
        'name': 'Asha',
        'phone': '9800000000',
        'email': '',
        ...extra,
        'website': '',
      });
      expect(sent.headers.containsKey('Authorization'), isFalse);
      expect(find.text(done), findsOneWidget);
    });
  }

  testWidgets('web to case requires every field and shows a refusal', (
    tester,
  ) async {
    final api = FakeApi()
      ..ok('GET /api/public/cases/c1', {
        'company_name': 'Acme',
        'headline': 'Request support',
      })
      ..on(
        'POST /api/public/cases/c1/submit',
        (_) => (429, {'detail': 'Slow down'}),
      );
    await open(tester, api, '/c/c1', small: true, locale: const Locale('hi'));
    await press(tester, find.text(translate('hi', 'Submit')));
    expect(api.to('POST /api/public/cases/c1/submit'), isEmpty);
    for (final (label, value) in [
      ('Name', 'A'),
      ('Email', 'a@b.co'),
      ('Subject', 'S'),
      ('Message', 'Body'),
    ]) {
      await fill(tester, '${translate('hi', label)} *', value);
    }
    await press(tester, find.text(translate('hi', 'Submit')));
    expect(api.requests.last.json, {
      'name': 'A',
      'email': 'a@b.co',
      'subject': 'S',
      'body': 'Body',
      'website': '',
    });
    expect(
      find.text(
        translate('hi', 'Too many submissions. Please try again later.'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('booking asks for a time and sends it in UTC', (tester) async {
    final api = FakeApi()
      ..ok('GET /api/public/book/b1', {
        'company_name': 'Acme',
        'host_name': 'Ravi',
        'headline': 'Book a meeting with Ravi',
        'duration_minutes': 60,
      })
      ..ok('POST /api/public/book/b1/submit', {'ok': true});
    await open(tester, api, '/book/b1', small: true);
    expect(find.text('60 minutes'), findsOneWidget);
    await fill(tester, 'Name *', 'A');
    await fill(tester, 'Email *', 'a@b.co');
    await press(tester, find.text('Book meeting'));
    expect(find.text('Please pick a date and time.'), findsOneWidget);

    await press(tester, find.text('Date and time *'));
    await press(tester, find.text('OK'));
    await press(tester, find.text('OK'));
    await press(tester, find.text('Book meeting'));
    final sent = api.requests.last.json;
    expect(sent.keys, {'name', 'email', 'starts_at', 'website'});
    expect(sent['starts_at'], endsWith('Z'));
    expect(find.text('Thanks. Your meeting is booked.'), findsOneWidget);
  });

  testWidgets('a dead link says so; a server failure can be retried', (
    tester,
  ) async {
    final api = FakeApi();
    await open(tester, api, '/f/gone');
    expect(find.text('Link not available'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);

    var calls = 0;
    api.on(
      'GET /api/public/forms/s1',
      (_) => ++calls == 1 ? (500, {'detail': 'Broken'}) : (200, _info),
    );
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go('/f/s1');
    await settle(tester);
    await press(tester, find.text('Retry'));
    expect(find.text('Tell us about the job'), findsOneWidget);
  });

  testWidgets('accepting a quote asks first, then reloads it', (tester) async {
    var accepted = false;
    final api = FakeApi()
      ..on(
        'GET /api/portal/quotes/t1',
        (_) => (
          200,
          {
            ...sample('quote'),
            'status': accepted ? 'accepted' : 'draft',
            'can_accept': !accepted,
            'can_reject': !accepted,
          },
        ),
      )
      ..on('POST /api/portal/quotes/t1/accept', (_) {
        accepted = true;
        return (200, sample('quote'));
      });
    await open(tester, api, '/p/quote/t1', small: true);
    expect(find.text('₹236.00'), findsOneWidget);
    await press(tester, find.text('Accept quote'));
    expect(find.text('Accept quote QUO-654325C0 for ₹236.00?'), findsOneWidget);
    expect(api.to('POST /api/portal/quotes/t1/accept'), isEmpty);
    await press(tester, find.widgetWithText(FilledButton, 'Accept quote').last);
    expect(api.to('POST /api/portal/quotes/t1/accept'), hasLength(1));
    expect(find.text('Reject'), findsNothing);
    expect(find.text('accepted'), findsOneWidget);
  });

  testWidgets('paying opens the provider, and the test page records it', (
    tester,
  ) async {
    var paid = false;
    final api = FakeApi()
      ..on(
        'GET /api/portal/invoices/t2',
        (_) => (
          200,
          {
            ...sample('invoice'),
            'status': paid ? 'Paid' : 'Pending',
            'payable': !paid,
          },
        ),
      )
      ..ok('POST /api/portal/invoices/t2/pay', {'payment_url': '/p/pay/k1'})
      ..ok('GET /api/portal/pay-stub/k1', {'available': true})
      ..on('POST /api/portal/pay-stub/k1', (_) {
        paid = true;
        return (200, {'status': 'paid', 'invoice_number': 'X'});
      });
    await open(tester, api, '/p/invoice/t2', small: true);
    await press(tester, find.text('Pay now'));
    await press(tester, find.text('Complete test payment'));
    expect(api.to('POST /api/portal/pay-stub/k1'), isEmpty);
    await press(
      tester,
      find.widgetWithText(FilledButton, 'Complete test payment').last,
    );
    expect(
      find.text('Payment recorded. You can close this page.'),
      findsOneWidget,
    );
    await press(tester, find.byType(BackButton));
    expect(find.text('Pay now'), findsNothing);
  });

  testWidgets('a real payment link leaves the app', (tester) async {
    final launched = <Uri>[];
    final api = FakeApi()
      ..ok('GET /api/portal/invoices/t3', {
        ...sample('invoice'),
        'status': 'Pending',
        'payable': true,
      })
      ..ok('POST /api/portal/invoices/t3/pay', {
        'payment_url': 'https://rzp.io/i/abc',
      });
    await open(tester, api, '/p/invoice/t3', launched: launched);
    await press(tester, find.text('Pay now'));
    expect(launched.single.toString(), 'https://rzp.io/i/abc');
  });

  test('booking info defaults null host_name and duration_minutes', () {
    final info = PublicFormInfo.fromJson(PublicFormKind.booking, {
      'headline': 'Book a call',
      'company_name': 'Acme',
      'host_name': null,
      'duration_minutes': null,
    });
    expect(info.hostName, '');
    expect(info.durationMinutes, 60);
  });

  test('isDeadLink treats 404 and 410 as dead links', () {
    DioException status(int code) => DioException(
      requestOptions: RequestOptions(path: '/test'),
      response: Response(
        requestOptions: RequestOptions(path: '/test'),
        statusCode: code,
      ),
    );
    expect(isDeadLink(status(404)), isTrue);
    expect(isDeadLink(status(410)), isTrue);
    expect(isDeadLink(status(500)), isFalse);
  });

  testWidgets('empty GST fields are hidden on public documents', (
    tester,
  ) async {
    final api = FakeApi()
      ..ok('GET /api/portal/invoices/empty-gst', {
        ...sample('invoice'),
        'seller_gstin': '',
        'buyer_gstin': '',
        'place_of_supply': '',
      });
    await open(tester, api, '/p/invoice/empty-gst');
    expect(find.textContaining('Seller GSTIN'), findsNothing);
    expect(find.textContaining('Buyer GSTIN'), findsNothing);
    expect(find.textContaining('Place of supply'), findsNothing);
  });

  testWidgets('privacy and about fit a small phone in Hindi', (tester) async {
    await open(
      tester,
      FakeApi(),
      '/about',
      small: true,
      locale: const Locale('hi'),
    );
    await tester.scrollUntilVisible(
      find.text(translate('hi', 'On the trial, from day one.')),
      300,
    );
    await tester.scrollUntilVisible(find.text('₹0'), 300);
    expect(find.text(translate('hi', 'for 14 days')), findsOneWidget);
    expect(find.text(translate('hi', 'No card required')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(translate('hi', 'Start 14-day trial')),
      300,
    );
    await tester.scrollUntilVisible(
      find.text(translate('hi', 'Privacy Policy')),
      300,
    );
    await press(tester, find.text(translate('hi', 'Privacy Policy')));
    await tester.scrollUntilVisible(find.text('privacy@perioxia.com'), 300);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the DPDP controls are offered to who may open them', (
    tester,
  ) async {
    await open(tester, FakeApi(), '/privacy', auth: signedIn(AppRole.admin));
    await tester.scrollUntilVisible(find.text('privacy@perioxia.com'), 300);
    expect(find.text('Account privacy settings'), findsOneWidget);
  });
}
