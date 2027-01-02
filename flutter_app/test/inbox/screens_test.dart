import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/routes/inbox_routes.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/data/repositories/search_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/conversations/presentation/conversation_thread_screen.dart';
import 'package:perioxia_crm/features/more/presentation/more_screen.dart';
import 'package:perioxia_crm/features/notifications/notification_link.dart';
import 'package:perioxia_crm/features/search/presentation/search_screen.dart';
import 'package:perioxia_crm/features/support/presentation/bug_report_screen.dart';

import '../ui/fixtures.dart';
import 'helpers.dart';

const _failed = 'Something went wrong. Please try again.';

Map<String, Object?> _empty(String key) => {
  key: <Object>[],
  'total': 0,
  'unread_count': 0,
};

void main() {
  late FakeApi api;

  setUp(() => api = FakeApi());

  /// Loading, data, empty, server error with retry, and a missing list key.
  void states(
    String name, {
    required String location,
    required String route,
    required String sample,
    required String key,
    required String dataText,
    required String emptyText,
    void Function(FakeApi api)? also,
  }) {
    group(name, () {
      setUp(() => also?.call(api));

      testWidgets('loading then data, on a small phone', (tester) async {
        final reply = Completer<Reply>();
        api.on(route, (_) => reply.future);
        await pumpInbox(tester, api, location, small: true);
        expect(find.byType(CircularProgressIndicator), findsWidgets);
        reply.complete((200, fixture(sample)));
        await settle(tester);
        expect(find.textContaining(dataText), findsWidgets);
        expect(tester.takeException(), isNull);
      });

      testWidgets('empty', (tester) async {
        api.ok(route, _empty(key));
        await pumpInbox(tester, api, location);
        expect(find.text(emptyText), findsOneWidget);
      });

      testWidgets('server error, then retry', (tester) async {
        api.on(route, (_) => (403, {'detail': 'Not allowed here'}));
        await pumpInbox(tester, api, location);
        expect(find.text('Not allowed here'), findsOneWidget);
        api.ok(route, fixture(sample));
        await tester.tap(find.text('Retry'));
        await settle(tester);
        expect(find.textContaining(dataText), findsWidgets);
      });

      testWidgets('a response without "$key" is an error', (tester) async {
        api.ok(route, {'total': 0});
        await pumpInbox(tester, api, location);
        expect(find.text(_failed), findsOneWidget);
        expect(find.text(emptyText), findsNothing);
      });
    });
  }

  states(
    'appointments',
    location: '/appointments',
    route: 'GET /api/meetings',
    sample: 'meetings',
    key: 'items',
    dataText: 'Site survey',
    emptyText: 'No appointments',
    also: (api) =>
        api.ok('GET /api/meetings/summary', fixture('meetings_summary')),
  );
  states(
    'conversations',
    location: '/conversations',
    route: 'GET /api/whatsapp/threads',
    sample: 'whatsapp_threads',
    key: 'items',
    dataText: 'Please share the quote',
    emptyText: 'No conversations yet',
  );
  states(
    'notifications',
    location: '/notifications',
    route: 'GET /api/notifications',
    sample: 'notifications',
    key: 'notifications',
    dataText: 'Approval needed',
    emptyText: 'No notifications',
  );

  group('appointments writes', () {
    setUp(() {
      api
        ..ok('GET /api/meetings', fixture('meetings'))
        ..ok('GET /api/meetings/summary', fixture('meetings_summary'))
        ..ok('GET /api/leads', fixture('leads_search'));
    });

    testWidgets('filters by bucket and pages with skip and limit', (
      tester,
    ) async {
      await pumpInbox(tester, api, '/appointments');
      await tester.tap(find.textContaining('Overdue'));
      await settle(tester);
      final asked = api
          .to('GET /api/meetings')
          .map((r) => r.uri.queryParameters)
          .where((query) => query['bucket'] == 'overdue')
          .toList();
      expect(asked.first, {'skip': '0', 'limit': '30', 'bucket': 'overdue'});
      // The sample reports more rows than one page holds.
      expect(asked[1]['skip'], '2');
    });

    testWidgets('complete sends the status once', (tester) async {
      final item =
          (fixtureMap('meetings')['items'] as List).first
              as Map<String, dynamic>;
      final reply = Completer<Reply>();
      api.on('PATCH /api/meetings/${item['id']}', (_) => reply.future);
      await pumpInbox(tester, api, '/appointments');
      await tester.tap(find.text('Complete').first);
      await tester.pump();
      await tester.tap(find.text('Complete').first);
      reply.complete((200, item));
      await settle(tester);
      expect(api.to('PATCH /api/meetings/${item['id']}').single.json, {
        'status': 'completed',
      });
      expect(find.text('Appointment completed.'), findsOneWidget);
    });

    testWidgets('a refused cancel shows the server message', (tester) async {
      final item =
          (fixtureMap('meetings')['items'] as List).first
              as Map<String, dynamic>;
      api.on(
        'PATCH /api/meetings/${item['id']}',
        (_) => (404, {'detail': 'Meeting not found'}),
      );
      await pumpInbox(tester, api, '/appointments');
      await tester.tap(find.text('Cancel appointment').first);
      await settle(tester);
      expect(find.text('Meeting not found'), findsOneWidget);
    });

    testWidgets('creates with subject, UTC time, lead and location', (
      tester,
    ) async {
      api.on('POST /api/meetings', (_) => (201, {'id': 99}));
      await pumpInbox(tester, api, '/appointments', small: true);
      await tester.tap(find.text('New Appointment'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, 'Visit');
      await tester.enterText(
        find.widgetWithText(TextField, 'Search or lead id'),
        'Inbox',
      );
      await settle(tester);
      final lead =
          (fixtureMap('leads_search')['items'] as List).first
              as Map<String, dynamic>;
      await tester.scrollUntilVisible(
        find.text(lead['name'] as String),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(lead['name'] as String));
      await settle(tester);
      await tester.scrollUntilVisible(
        find.text('Save'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Save'));
      await settle(tester);
      final body = api.to('POST /api/meetings').single.json;
      expect(body['subject'], 'Visit');
      expect(body['lead_id'], lead['id']);
      expect(body['location'], isNull);
      expect(DateTime.parse(body['starts_at'] as String).isUtc, isTrue);
      expect(tester.takeException(), isNull);
    });
  });

  group('WhatsApp thread', () {
    const location =
        '/conversations/thread?leadId=49&name=Lead&phone=9811139723';
    final open = {...fixtureMap('whatsapp_messages'), 'session_open': true};
    final closed = {
      ...fixtureMap('whatsapp_messages'),
      'session_open': false,
      'session_expires_at': null,
    };
    Map<String, Object?> sent(String status, [String? error]) => {
      ...(fixtureMap('whatsapp_messages')['items'] as List).first
          as Map<String, dynamic>,
      'direction': 'outbound',
      'status': status,
      'error': error,
    };

    setUp(
      () =>
          api.ok('GET /api/whatsapp/templates', fixture('whatsapp_templates')),
    );

    testWidgets('closed window offers only a template', (tester) async {
      api
        ..ok('GET /api/whatsapp/messages', closed)
        ..on('POST /api/whatsapp/send', (_) => (201, sent('sent')));
      await pumpInbox(tester, api, location, small: true);
      expect(find.textContaining('window is closed'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      await tester.tap(find.text('Send template'));
      await settle(tester);
      await tester.tap(find.text('inbox_qa_followup').last);
      await settle(tester);
      expect(api.to('POST /api/whatsapp/send').single.json, {
        'lead_id': 49,
        'template_id': 1,
      });
      expect(tester.takeException(), isNull);
    });

    testWidgets('open window sends a session reply', (tester) async {
      api
        ..ok('GET /api/whatsapp/messages', open)
        ..on('POST /api/whatsapp/session-send', (_) => (201, sent('sent')));
      await pumpInbox(tester, api, location);
      await tester.enterText(find.byType(TextField), 'On its way');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(api.to('POST /api/whatsapp/session-send').single.json, {
        'body': 'On its way',
        'lead_id': 49,
      });
      expect(find.widgetWithText(TextField, 'On its way'), findsNothing);
    });

    testWidgets('a send the provider refused is not reported as sent', (
      tester,
    ) async {
      api
        ..ok('GET /api/whatsapp/messages', open)
        ..on(
          'POST /api/whatsapp/session-send',
          (_) => (201, sent('failed', 'Invalid destination')),
        );
      await pumpInbox(tester, api, location);
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(find.text('Invalid destination'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Hello'), findsOneWidget);
    });

    testWidgets('a client thread can be replied to', (tester) async {
      api.ok('GET /api/whatsapp/messages', open);
      await pumpInbox(
        tester,
        api,
        '/conversations/thread?clientId=2&name=C&phone=9811139723',
      );
      expect(find.byTooltip('Send'), findsOneWidget);
      expect(find.byTooltip('Attach a file'), findsOneWidget);
      expect(api.to('GET /api/whatsapp/messages').single.uri.queryParameters, {
        'client_id': '2',
      });
    });

    testWidgets('empty and error states', (tester) async {
      api.ok('GET /api/whatsapp/messages', {
        'items': <Object>[],
        'total': 0,
        'session_open': false,
        'session_expires_at': null,
      });
      await pumpInbox(tester, api, location);
      expect(find.text('No messages yet'), findsOneWidget);
      api.on(
        'GET /api/whatsapp/messages',
        (_) => (404, {'detail': 'Lead not found'}),
      );
      await tester.tap(find.byTooltip('Refresh'));
      await settle(tester);
      expect(find.text('Lead not found'), findsOneWidget);
    });

    test('wa.me gets the country code', () {
      expect(whatsAppNumber('98111 39723'), '919811139723');
      expect(whatsAppNumber('09811139723'), '919811139723');
      expect(whatsAppNumber('+91 98111 39723'), '919811139723');
      expect(whatsAppNumber(''), '');
    });
  });

  group('notifications', () {
    setUp(() {
      api.ok('GET /api/notifications', fixture('notifications'));
    });

    testWidgets('tapping marks it read once', (tester) async {
      final item =
          (fixtureMap('notifications')['notifications'] as List).first
              as Map<String, dynamic>;
      api.ok('POST /api/notifications/${item['id']}/read', {'message': 'ok'});
      // A manager has no approvals screen, so the tap stays on this list.
      await pumpInbox(tester, api, '/notifications', role: AppRole.manager);
      await tester.tap(find.text(item['title'] as String).first);
      await settle(tester);
      await tester.tap(find.text(item['title'] as String).first);
      await settle(tester);
      expect(
        api.to('POST /api/notifications/${item['id']}/read'),
        hasLength(1),
      );
    });

    testWidgets('mark all read, and its error', (tester) async {
      api.on(
        'POST /api/notifications/read-all',
        (_) => (503, {'detail': 'Try later'}),
      );
      await pumpInbox(tester, api, '/notifications');
      await tester.tap(find.byTooltip('Mark all read'));
      await settle(tester);
      expect(find.text('Try later'), findsOneWidget);
      expect(api.to('POST /api/notifications/read-all').single.body, isEmpty);
    });

    testWidgets('asks for the next page', (tester) async {
      api.on('GET /api/notifications', (request) {
        final skip = int.parse(request.uri.queryParameters['skip']!);
        final one =
            (fixtureMap('notifications')['notifications'] as List).first
                as Map<String, dynamic>;
        return (
          200,
          {
            'notifications': [
              for (var i = skip; i < (skip + 30).clamp(0, 45); i++)
                {...one, 'id': i, 'title': 'Note $i'},
            ],
            'unread_count': 45,
            'total': 45,
          },
        );
      });
      await pumpInbox(tester, api, '/notifications');
      await tester.scrollUntilVisible(find.text('Note 44'), 500);
      expect(
        api.to('GET /api/notifications').map((r) => r.uri.query),
        containsAll(['skip=0&limit=30', 'skip=30&limit=30']),
      );
    });

    test('web links map to app routes the role may open', () {
      expect(
        appPathForWebLink('/sales/invoices/8', AppRole.sales),
        '/invoices/8',
      );
      expect(
        appPathForWebLink('/manager/leads/4', AppRole.manager),
        '/leads/4',
      );
      expect(
        appPathForWebLink('/sales/follow-ups', AppRole.sales),
        '/follow-ups',
      );
      expect(
        appPathForWebLink('/settings/leave', AppRole.md),
        '/settings/leave',
      );
      expect(
        appPathForWebLink('/admin/approvals?tab=deals', AppRole.admin),
        '/admin-approvals?tab=deals',
      );
      expect(
        appPathForWebLink('/platform/requests', AppRole.platformAdmin),
        '/platform-requests',
      );
      expect(appPathForWebLink('/sales/orders', AppRole.sales), '/orders');
      expect(appPathForWebLink('/sales/quotes', AppRole.sales), '/quotes');
      expect(appPathForWebLink('/sales/quotes/7', AppRole.sales), '/quotes/7');
      expect(appPathForWebLink('/sales/accounts', AppRole.sales), '/accounts');
      expect(
        appPathForWebLink('/sales/accounts/3', AppRole.sales),
        '/accounts/3',
      );
      expect(appPathForWebLink('/sales/cases', AppRole.sales), '/cases');
      expect(
        appPathForWebLink('/sales/campaigns', AppRole.sales),
        '/campaigns',
      );
      expect(
        appPathForWebLink('/sales/campaigns/9', AppRole.sales),
        '/campaigns/9',
      );
      expect(
        appPathForWebLink('/settings/security', AppRole.platformAdmin),
        '/settings/2fa',
      );
      expect(
        appPathForWebLink('/md/approvals?tab=quotes', AppRole.md),
        '/sales-approvals?tab=quotes',
      );
      expect(appPathForWebLink('/admin/approvals', AppRole.sales), isNull);
      expect(appPathForWebLink('/purchase/stock', AppRole.purchase), '/stock');
      expect(appPathForWebLink('/unknown/page', AppRole.sales), isNull);
      expect(appPathForWebLink(null, AppRole.sales), isNull);
    });
  });

  group('search', () {
    testWidgets('hint, data and opening a record', (tester) async {
      api.ok('GET /api/search', fixture('search'));
      await pumpInbox(tester, api, '/search', small: true);
      expect(find.text('Type at least two letters.'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Konkan');
      await settle(tester);
      expect(api.to('GET /api/search').single.uri.queryParameters, {
        'q': 'Konkan',
      });
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Konkan Foods').last);
      await settle(tester);
      expect(find.textContaining('opened /clients/'), findsOneWidget);
    });

    testWidgets('empty, error and missing key', (tester) async {
      api.ok('GET /api/search', {'results': <Object>[], 'total': 0});
      await pumpInbox(tester, api, '/search');
      await tester.enterText(find.byType(TextField), 'zz');
      await settle(tester);
      expect(find.text('No results found'), findsOneWidget);
      api.on('GET /api/search', (_) => (503, {'detail': 'Search is down'}));
      await tester.enterText(find.byType(TextField), 'yy');
      await settle(tester);
      expect(find.text('Search is down'), findsOneWidget);
      api.ok('GET /api/search', {'total': 0});
      await tester.enterText(find.byType(TextField), 'xx');
      await settle(tester);
      expect(find.text(_failed), findsOneWidget);
    });

    test('a result the role cannot open has no path', () {
      SearchResult result(String type, {String? url, String title = 't'}) =>
          SearchResult(type: type, id: 5, title: title, url: url);
      expect(searchResultPath(result('lead'), AppRole.manager), '/leads/5');
      expect(
        searchResultPath(result('invoice'), AppRole.purchase),
        '/purchase-invoice/5',
      );
      expect(
        searchResultPath(
          result('client', title: 'Acme Co'),
          AppRole.purchase,
        ),
        '/purchase-invoices?search=Acme+Co',
      );
      expect(
        searchResultPath(
          result(
            'client',
            title: 'Acme Co',
            url: '/purchase/invoices?search=Acme',
          ),
          AppRole.purchase,
        ),
        '/purchase-invoices?search=Acme',
      );
      expect(searchResultPath(result('invoice'), AppRole.admin), isNull);
    });

    test('SearchResult parses optional url', () {
      final parsed = SearchResult.fromJson({
        'type': 'client',
        'id': 2,
        'title': 'Beta',
        'url': '/purchase/invoices?search=Beta',
      });
      expect(parsed.url, '/purchase/invoices?search=Beta');
    });
  });

  group('AI assistant', () {
    testWidgets('sends the message the server expects and shows the steps', (
      tester,
    ) async {
      final reply = Completer<Reply>();
      api.on('POST /api/ai/company-assistant', (_) => reply.future);
      await pumpInbox(tester, api, '/assistant', small: true);
      expect(find.textContaining('Ask anything'), findsOneWidget);
      await tester.tap(find.text('Preview only (do not apply changes)'));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'List teams');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(find.textContaining('Working on your request'), findsOneWidget);
      reply.complete((
        200,
        {
          'message': 'Here are the teams.',
          'executed_actions': [
            {
              'action': 'list_teams',
              'params': <String, Object>{},
              'result': {'teams': <Object>[]},
            },
            {
              'action': 'delete_team',
              'params': {'team_id': 1},
              'result': {'status': 'error', 'detail': 'Team has members'},
            },
          ],
        },
      ));
      await settle(tester);
      final body = api.to('POST /api/ai/company-assistant').single.json;
      expect(body['message'], 'List teams');
      expect(body['dry_run'], isTrue);
      expect(body['context']['recent_messages'], [
        {'role': 'user', 'text': 'List teams'},
      ]);
      expect(find.text('Here are the teams.'), findsOneWidget);
      expect(find.text('2 step(s)'), findsOneWidget);
      expect(find.text('Delete team · Not completed'), findsOneWidget);
      expect(find.text('Team has members'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the server error', (tester) async {
      api.on(
        'POST /api/ai/company-assistant',
        (_) => (503, {'detail': 'GEMINI_API_KEY not configured'}),
      );
      await pumpInbox(tester, api, '/assistant');
      await tester.enterText(find.byType(TextField), 'Hello');
      await tester.pump();
      await tester.tap(find.byTooltip('Send'));
      await settle(tester);
      expect(
        find.text("I couldn't run that: GEMINI_API_KEY not configured"),
        findsOneWidget,
      );
    });
  });

  group('bug report', () {
    final shot = BugReportFile(
      name: 'shot.png',
      size: 4,
      open: () => Stream.value([1, 2, 3, 4]),
    );

    testWidgets('sends message, category and files', (tester) async {
      api.ok('POST /api/bug-report', {'message': 'Bug report recorded.'});
      await pumpInbox(
        tester,
        api,
        '/report-bug',
        small: true,
        overrides: [
          bugReportPickerProvider.overrideWithValue(() async => [shot]),
        ],
      );
      final page = find.byType(Scrollable).first;
      await tester.tap(find.text('UI Issue'));
      await tester.enterText(find.byType(TextField), 'The list does not load');
      await tester.pump();
      for (final target in ['Add screenshots or videos', 'Submit Bug Report']) {
        await tester.scrollUntilVisible(
          find.text(target),
          150,
          scrollable: page,
        );
        await tester.ensureVisible(find.text(target));
        await tester.pump();
        await tester.tap(find.text(target));
        await settle(tester);
      }
      final request = api.to('POST /api/bug-report').single;
      expect(request.body, contains('name="message"'));
      expect(request.body, contains('The list does not load'));
      expect(request.body, contains('UI Issue'));
      expect(request.body, contains('name="files"; filename="shot.png"'));
      await tester.scrollUntilVisible(
        find.text('Bug report recorded.'),
        -150,
        scrollable: page,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows the server error and keeps the text', (tester) async {
      api.on(
        'POST /api/bug-report',
        (_) => (400, {'detail': 'Maximum 5 files allowed.'}),
      );
      await pumpInbox(tester, api, '/report-bug');
      await tester.enterText(find.byType(TextField), 'Something is broken');
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text('Submit Bug Report'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Submit Bug Report'));
      await settle(tester);
      expect(find.text('Maximum 5 files allowed.'), findsOneWidget);
      expect(find.text('Something is broken'), findsOneWidget);
    });

    testWidgets('shows media icons, sizes, and enforces multi-select limits', (
      tester,
    ) async {
      BugReportFile file(String name, int size) =>
          BugReportFile(name: name, size: size, open: () => Stream.value([1]));
      final picked = [
        file('photo.png', 1468006),
        file('clip.mp4', 2048),
        file('log.txt', 512),
        file('too_big.mp4', 11 * 1024 * 1024),
        file('a.png', 100),
        file('b.png', 100),
        file('extra.png', 100),
      ];
      await pumpInbox(
        tester,
        api,
        '/report-bug',
        overrides: [bugReportPickerProvider.overrideWithValue(() async => picked)],
      );
      final page = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Add screenshots or videos'),
        150,
        scrollable: page,
      );
      await tester.tap(find.text('Add screenshots or videos'));
      await settle(tester);
      expect(find.byIcon(Icons.image_outlined), findsWidgets);
      expect(find.byIcon(Icons.videocam_outlined), findsOneWidget);
      expect(find.byIcon(Icons.insert_drive_file_outlined), findsOneWidget);
      expect(find.text('1.4 MB'), findsOneWidget);
      expect(find.text('2 KB'), findsOneWidget);
      expect(find.text('512 B'), findsOneWidget);
      expect(find.text('extra.png'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('At most 5 files can be attached.'),
        150,
        scrollable: page,
      );
      expect(find.text('At most 5 files can be attached.'), findsOneWidget);
    });
  });

  group('chat route and More gate', () {
    testWidgets('/chat?c=id redirects to /chat/id', (tester) async {
      final router = GoRouter(
        initialLocation: '/chat?c=12',
        routes: [
          for (final route in inboxRoutes)
            if (route is GoRoute && route.path == '/chat')
              GoRoute(
                path: route.path,
                redirect: route.redirect,
                builder: (_, _) => const Text('chat list'),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (_, state) =>
                        Text('chat ${state.pathParameters['id']}'),
                  ),
                ],
              ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await settle(tester);
      expect(find.text('chat 12'), findsOneWidget);
    });

    testWidgets('More hides /chat only when status returns enabled: false', (
      tester,
    ) async {
      Future<void> pumpMore(FakeApi server) async {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            retry: (_, _) => null,
            overrides: [
              httpAdapterProvider.overrideWithValue(server),
              authProvider.overrideWith(
                () => FixedAuth(signedIn(AppRole.sales)),
              ),
            ],
            child: MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: GoRouter(
                routes: [
                  GoRoute(path: '/', builder: (_, _) => const MoreScreen()),
                ],
              ),
            ),
          ),
        );
        await settle(tester);
      }

      api.ok('GET /api/chat/status', {'enabled': false});
      await pumpMore(api);
      await tester.scrollUntilVisible(
        find.text('Inbox'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chat'), findsNothing);

      final failing = FakeApi()
        ..on('GET /api/chat/status', (_) => (500, {'detail': 'boom'}));
      await pumpMore(failing);
      await tester.scrollUntilVisible(
        find.text('Chat'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Chat'), findsOneWidget);
    });
  });
}
