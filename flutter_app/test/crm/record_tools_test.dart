import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/clients/presentation/client_detail_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';

import '../sales/fixtures.dart';
import '../sales/harness.dart';
import 'support.dart';

const _lead = LeadDetailScreen(leadId: 2);

void main() {
  testWidgets('custom fields are saved as they are shown', (tester) async {
    final field =
        (live('custom_fields')['items'] as List).first as Map<String, dynamic>;
    final server = crmServer()
      ..get('/api/custom-fields', live('custom_fields'));
    await pumpScreen(tester, server, _lead);

    await showInPage(tester, find.text('Save fields'));
    await tester.enterText(find.byType(TextFormField), '25');
    await tapInPage(tester, find.text('Save fields'));
    expect(server.writes.single.method, 'PUT');
    expect(server.sent(server.writes.single), {
      'custom_fields': {field['field_key']: '25'},
    });
  });

  testWidgets('blank company details are filled from the domain', (
    tester,
  ) async {
    final server = crmServer()
      ..get('/api/leads/2', {...fixture('lead_detail'), 'enriched_at': null});
    await pumpScreen(tester, server, _lead);
    await tapInPage(tester, find.text('Fill from domain'));
    expect(server.writes.single.path, '/api/leads/2/enrich');
  });

  testWidgets('an email goes to the lead and a failed delivery is said', (
    tester,
  ) async {
    final server = crmServer()
      ..routes['POST /api/emails'] = ((_) => (201, {'status': 'failed'}));
    await pumpScreen(tester, server, _lead);
    await tapInPage(tester, find.widgetWithText(ExpansionTile, 'Email'));
    await tapInPage(tester, find.text('Send email'));
    expect(find.textContaining('Sending via company SMTP'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Subject'), 'Hi');
    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'There');
    await tester.tap(find.widgetWithText(FilledButton, 'Send email'));
    await tester.pumpAndSettle();
    final sent = server.sent(server.writes.single);
    expect(sent['lead_id'], 2);
    expect(sent['subject'], 'Hi');
    expect(sent['body'], 'There');
    expect(find.text('The email could not be delivered.'), findsOneWidget);
  });

  testWidgets('only the md exports or erases personal data', (tester) async {
    await pumpScreen(tester, crmServer(), _lead);
    await tester.drag(find.byType(ListView).first, const Offset(0, -4000));
    await tester.pumpAndSettle();
    expect(find.text('Erase PII'), findsNothing);

    final server = crmServer()
      ..get('/api/privacy/export/leads/2', {'id': 2, 'name': 'A'})
      ..routes['POST /api/privacy/erase/leads/2'] = ((_) =>
          (200, {'ok': true}));
    final phone = Phone();
    await pumpScreen(
      tester,
      server,
      _lead,
      role: AppRole.md,
      overrides: phone.overrides,
    );
    await tapInPage(tester, find.text('Export data'));
    expect(phone.files.keys.single, 'lead-2-export.json');
    expect(jsonDecode(utf8.decode(phone.files.values.single)), {
      'id': 2,
      'name': 'A',
    });

    await tapInPage(tester, find.text('Erase PII'));
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Erase PII'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/privacy/erase/leads/2');
  });

  testWidgets('a rep orders, quotes and reaches documents and cases', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      crmServer(),
      const ClientDetailScreen(clientId: 1),
    );
    expect(find.text('Create Order'), findsOneWidget);
    expect(find.text('Quotation'), findsOneWidget);
    await showInPage(tester, find.text('Documents'));
    await showInPage(tester, find.text('Cases'));
    expect(tester.takeException(), isNull);

    await pumpScreen(
      tester,
      crmServer(),
      const ClientDetailScreen(clientId: 1),
      role: AppRole.manager,
    );
    expect(find.text('Create Order'), findsNothing);
    expect(find.text('Quotation'), findsNothing);
  });

  testWidgets('a client\'s custom values are saved and its data erased', (
    tester,
  ) async {
    final field =
        (live('custom_fields')['items'] as List).first as Map<String, dynamic>;
    final server = crmServer()
      ..get('/api/custom-fields', live('custom_fields'))
      ..routes['POST /api/privacy/erase/clients/1'] = ((_) =>
          (200, {'ok': true}));
    await pumpScreen(
      tester,
      server,
      const ClientDetailScreen(clientId: 1),
      role: AppRole.md,
    );

    await showInPage(tester, find.text('Save fields'));
    expect(server.queries('/api/custom-fields').single, {
      'entity_type': 'client',
    });
    await tester.enterText(find.byType(TextFormField), '7');
    await tapInPage(tester, find.text('Save fields'));
    expect(server.writes.single.method, 'PUT');
    expect(server.writes.single.path, '/api/clients/1');
    expect(server.sent(server.writes.single), {
      'custom_fields': {field['field_key']: '7'},
    });

    // The snack bar of the save lies over the button until it goes.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tapInPage(tester, find.text('Erase PII'));
    expect(find.textContaining('Invoices are kept'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Erase PII'));
    await tester.pumpAndSettle();
    expect(server.writes.last.path, '/api/privacy/erase/clients/1');
  });

  testWidgets('WhatsApp panel sends template with variables and session reply', (
    tester,
  ) async {
    final server = crmServer()
      ..get('/api/whatsapp/templates', {
        'items': [
          {'id': 5, 'name': 'welcome_tpl', 'body': 'Hello {{1}}, from {{2}}'},
        ],
        'total': 1,
      })
      ..get('/api/whatsapp/messages', {
        'items': [
          {
            'id': 1,
            'direction': 'inbound',
            'body': 'Hi',
            'status': 'received',
            'created_at': '2026-12-31T10:00:00Z',
          },
        ],
        'total': 1,
        'session_open': true,
      })
      ..routes['POST /api/whatsapp/send'] = ((_) => (
        201,
        {
          'id': 2,
          'template_id': 5,
          'direction': 'outbound',
          'status': 'sent',
          'created_at': '2026-12-31T10:01:00Z',
        },
      ))
      ..routes['POST /api/whatsapp/session-send'] = ((_) => (
        201,
        {
          'id': 3,
          'direction': 'outbound',
          'body': 'Calling shortly',
          'status': 'sent',
          'created_at': '2026-12-31T10:02:00Z',
        },
      ));
    await pumpScreen(tester, server, _lead);
    await tapInPage(tester, find.widgetWithText(ExpansionTile, 'WhatsApp'));

    await tester.tap(find.byType(DropdownButtonFormField<int?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('welcome_tpl').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Variable 1'),
      'Diya',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Variable 2'),
      'Perioxia',
    );
    final beforeMessages = server.queries('/api/whatsapp/messages').length;
    final beforeTimeline = server.queries('/api/timeline/lead/2').length;

    await tapInPage(tester, find.text('Send template'));
    expect(server.writes.single.path, '/api/whatsapp/send');
    expect(server.sent(server.writes.single), {
      'lead_id': 2,
      'template_id': 5,
      'params': ['Diya', 'Perioxia'],
    });
    expect(server.queries('/api/whatsapp/messages').length, greaterThan(beforeMessages));
    expect(server.queries('/api/timeline/lead/2').length, greaterThan(beforeTimeline));

    await tester.enterText(
      find.widgetWithText(TextField, 'Reply in the 24-hour session window'),
      'Calling shortly',
    );
    await tester.pumpAndSettle();
    await tapInPage(tester, find.text('Send session message'));
    expect(server.writes.last.path, '/api/whatsapp/session-send');
    expect(server.sent(server.writes.last), {
      'lead_id': 2,
      'body': 'Calling shortly',
    });
  });
}
