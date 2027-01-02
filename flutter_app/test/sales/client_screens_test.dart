import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/clients/presentation/client_detail_screen.dart';
import 'package:perioxia_crm/features/clients/presentation/clients_list_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_invoices_screen.dart';

import 'fixtures.dart';
import 'harness.dart';

class _MdAuth extends AuthNotifier {
  @override
  AuthState build() => const AuthState(
    status: AuthStatus.authenticated,
    user: User(
      id: 1,
      email: 'md@example.com',
      fullName: 'MD User',
      role: 'md',
      companyId: 1,
    ),
  );
}

const _detail = ClientDetailScreen(clientId: 1);

void main() {
  testWidgets('clients list: data, search, empty and error', (tester) async {
    final server = salesServer();
    await pumpScreen(tester, server, const ClientsListScreen());
    expect(find.text('Neel Motors'), findsWidgets);
    expect(server.queries('/api/clients').first, {'skip': '0', 'limit': '50'});

    await tester.enterText(find.byType(TextField), 'neel');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(server.queries('/api/clients').last['search'], 'neel');
    expect(tester.takeException(), isNull);

    final empty = salesServer()
      ..get('/api/clients', {'items': <Object>[], 'total': 0});
    await pumpScreen(tester, empty, const ClientsListScreen());
    expect(find.text('No clients yet'), findsOneWidget);

    final refused = salesServer()
      ..get('/api/clients', {'detail': 'Not allowed'}, 403);
    await pumpScreen(tester, refused, const ClientsListScreen());
    expect(find.text('Not allowed'), findsOneWidget);
  });

  testWidgets('client detail shows churn and invoices in rupees', (
    tester,
  ) async {
    await pumpScreen(tester, salesServer(), _detail);
    expect(find.text('Churn low'), findsOneWidget);
    await showInPage(tester, find.text('DRAFT-661C3CED'));
    expect(find.text('₹1,768.82'), findsOneWidget);
    await tester.tap(find.text('DRAFT-661C3CED'));
    await tester.pumpAndSettle();
    expect(find.text('page /invoices/1'), findsOneWidget);
  });

  testWidgets('client detail: a refusal reads as such', (tester) async {
    final server = salesServer()
      ..get('/api/clients/1', {
        'detail': 'You do not have access to this client',
      }, 403);
    await pumpScreen(tester, server, _detail);
    expect(find.text('You do not have access to this client'), findsOneWidget);
    expect(find.byTooltip('Add Note'), findsNothing);
  });

  testWidgets('clearing the GSTIN sends an empty string', (tester) async {
    final server = salesServer()
      ..get('/api/clients/1', {
        ...fixture('client_detail'),
        'gstin': '27AAAAA0000A1Z5',
      });
    await pumpScreen(tester, server, _detail);
    final field = find.widgetWithText(TextField, 'GSTIN');
    await showInPage(tester, field);
    await tester.enterText(field, '');
    await tapInPage(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(server.writes.single.method, 'PUT');
    expect(server.writes.single.path, '/api/clients/1');
    expect(server.sent(server.writes.single), {'gstin': ''});
  });

  testWidgets('the account can be unlinked, and a new one created', (
    tester,
  ) async {
    final server = salesServer();
    server.routes['POST /api/accounts'] = (_) =>
        (201, {'id': 9, 'name': 'New Co'});
    await pumpScreen(tester, server, _detail);

    await tapInPage(tester, find.byType(DropdownButtonFormField<int?>));
    await tester.tap(find.text('No account').last);
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.last), {'account_id': null});

    final name = find.widgetWithText(TextField, 'New account name');
    await showInPage(tester, name);
    await tester.enterText(name, 'New Co');
    await tapInPage(tester, find.widgetWithText(OutlinedButton, 'Create'));
    expect(server.sent(server.writes[1]), {'name': 'New Co'});
    expect(server.writes.last.path, '/api/clients/1');
    expect(server.sent(server.writes.last), {'account_id': 9});
  });

  testWidgets('a note is added to the client', (tester) async {
    final server = salesServer();
    await pumpScreen(tester, server, _detail);
    await tester.tap(find.byTooltip('Add Note'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Renewal due');
    await tapInPage(tester, find.text('Save Note'));
    expect(server.writes.single.path, '/api/clients/1/notes');
    expect(server.sent(server.writes.single), {'content': 'Renewal due'});
  });

  testWidgets('a manager reads a client but cannot change it', (tester) async {
    await pumpScreen(tester, salesServer(), _detail, role: AppRole.manager);
    expect(find.byTooltip('Add Note'), findsNothing);
    expect(find.byTooltip('Add Task'), findsNothing);
    await showInPage(tester, find.text('Additional Details'));
    expect(find.widgetWithText(TextField, 'GSTIN'), findsNothing);
  });

  testWidgets('MD sees View all on client invoices opening MdInvoicesScreen filtered', (
    tester,
  ) async {
    final server = salesServer()
      ..get('/api/md/invoices', {
        'invoices': [
          {
            'db_id': 1,
            'id': 'INV-100',
            'client': 'Sahyadri Clinic',
            'amount': '₹5,000.00',
            'status': 'Paid',
            'paymentStatus': 'Paid',
            'dueDate': '2026-12-31',
            'sales_rep_name': 'QA Sales',
          },
          {
            'db_id': 2,
            'id': 'INV-200',
            'client': 'Other Corp',
            'amount': '₹3,000.00',
            'status': 'Pending',
            'paymentStatus': 'Unpaid',
            'dueDate': '2026-12-31',
            'sales_rep_name': 'QA Sales',
          },
        ],
        'total': 2,
      });

    // Sales does not see View all.
    await pumpScreen(tester, server, _detail, role: AppRole.sales);
    await showInPage(tester, find.text('Orders & Invoices'));
    expect(find.text('View all'), findsNothing);

    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const ClientDetailScreen(clientId: 1),
        ),
        GoRoute(
          path: '/md-invoices',
          builder: (_, state) => MdInvoicesScreen(
            initialSearch: state.uri.queryParameters['search'],
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        httpAdapterProvider.overrideWithValue(server),
        authProvider.overrideWith(_MdAuth.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light,
          supportedLocales: supportedLocales,
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tapInPage(tester, find.text('View all'));
    expect(find.text('INV-100'), findsOneWidget);
    expect(find.text('INV-200'), findsNothing);
    expect(find.byType(MdInvoicesScreen), findsOneWidget);
  });
}
