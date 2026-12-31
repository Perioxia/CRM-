import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/documents/presentation/documents_section.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';

import '../net/fake_server.dart';
import '../sales/harness.dart';
import 'support.dart';

const _documents = Scaffold(
  body: SingleChildScrollView(
    child: DocumentsSection(owner: (type: 'lead', id: 2)),
  ),
);

Future<void> _openDocuments(WidgetTester tester) async {
  await tester.tap(find.text('Documents'));
  await tester.pumpAndSettle();
}

Future<void> _menu(WidgetTester tester, String choice) async {
  await tester.tap(find.byTooltip('More actions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(choice));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a document is shared, uploaded and deleted', (tester) async {
    final server = crmServer()
      ..routes['GET /api/documents/download/1'] = ((_) => (200, 'hello'))
      ..routes['POST /api/documents/upload'] = ((_) => (200, {'id': 2}));
    final phone = Phone(pick: 'quote.pdf', content: 'PDF');
    await pumpScreen(tester, server, _documents, overrides: phone.overrides);
    await _openDocuments(tester);
    expect(find.text('crm.txt'), findsOneWidget);

    await tester.tap(find.byTooltip('Download'));
    await tester.pumpAndSettle();
    expect(phone.files.keys.single, 'crm.txt');

    await tester.tap(find.text('Upload File'));
    await tester.pumpAndSettle();
    final upload = server.writes.single;
    expect(upload.path, '/api/documents/upload');
    expect(upload.body, contains('name="lead_id"\r\n\r\n2'));
    expect(upload.body, contains('filename="quote.pdf"'));

    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete document "crm.txt"?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(server.writes.last.method, 'DELETE');
    expect(server.writes.last.path, '/api/documents/1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('a type the server refuses is not sent', (tester) async {
    final server = crmServer();
    final phone = Phone(pick: 'run.exe');
    await pumpScreen(tester, server, _documents, overrides: phone.overrides);
    await _openDocuments(tester);
    await tester.tap(find.text('Upload File'));
    await tester.pumpAndSettle();
    expect(find.text('This file type is not supported.'), findsOneWidget);
    expect(server.writes, isEmpty);
  });

  testWidgets('a rep cannot delete a colleague\'s upload', (tester) async {
    final server = crmServer()
      ..get('/api/documents/lead/2', [
        {...liveList('documents').first as Map, 'uploaded_by_id': 9},
      ]);
    await pumpScreen(tester, server, _documents);
    await _openDocuments(tester);
    expect(find.byTooltip('Download'), findsOneWidget);
    expect(find.byTooltip('Delete'), findsNothing);

    await pumpScreen(tester, server, _documents, role: AppRole.md);
    await _openDocuments(tester);
    expect(find.byTooltip('Delete'), findsOneWidget);
  });

  testWidgets('import: preview, map an extra column, then commit', (
    tester,
  ) async {
    Reply preview(Call _) => (200, live('import_preview'));
    final server = crmServer()
      ..routes['POST /api/import/leads/preview'] = preview
      ..routes['POST /api/import/leads/commit'] = ((_) =>
          (200, {'created': 1}));
    final phone = Phone(pick: 'leads.csv');
    await pumpScreen(
      tester,
      server,
      const LeadsListScreen(),
      overrides: phone.overrides,
    );

    await _menu(tester, 'Import CSV');
    await tester.tap(find.text('Choose CSV or Excel (.xlsx) file'));
    await tester.pumpAndSettle();
    expect(server.writes.single.body, isNot(contains('name="mapping"')));

    await tapInPage(tester, find.widgetWithText(CheckboxListTile, 'Extra'));
    Map<String, dynamic> mapping(Call call) => jsonDecode(
      RegExp(r'name="mapping"\r\n\r\n(.*)\r\n')
          .firstMatch(call.body)!
          .group(1)!,
    ) as Map<String, dynamic>;
    const expected = {
      'name': 'Name',
      'email': 'Email',
      'phone': 'Phone',
      'notes_extra': ['Extra'],
    };
    expect(mapping(server.writes.last), expected);

    await tapInPage(tester, find.text('Import 1 new'));
    expect(server.writes.last.path, '/api/import/leads/commit');
    expect(mapping(server.writes.last), expected);
    expect(find.text('Imported 1 rows.'), findsOneWidget);
  });

  testWidgets('import: the server\'s reason is shown', (tester) async {
    final server = crmServer()
      ..routes['POST /api/import/leads/preview'] = ((_) =>
          (400, {'detail': 'CSV mapping must include a name column'}));
    final phone = Phone(pick: 'leads.csv');
    await pumpScreen(
      tester,
      server,
      const LeadsListScreen(),
      overrides: phone.overrides,
    );
    await _menu(tester, 'Import CSV');
    await tester.tap(find.text('Choose CSV or Excel (.xlsx) file'));
    await tester.pumpAndSettle();
    expect(find.text('CSV mapping must include a name column'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('undo asks first and names how many go', (tester) async {
    final server = crmServer()
      ..get('/api/import/last', live('import_last'))
      ..routes['POST /api/import/undo'] = ((_) =>
          (200, {'removed': 1, 'skipped': 0}));
    await pumpScreen(tester, server, const LeadsListScreen());

    await _menu(tester, 'Undo last import');
    expect(find.textContaining('Remove the 1 leads'), findsOneWidget);
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Undo last import'));
    await tester.pumpAndSettle();
    expect(server.writes.single.path, '/api/import/undo');
    expect(find.text('Removed 1, kept 0.'), findsOneWidget);
  });

  testWidgets('the website form and chat widget can be copied or shared', (
    tester,
  ) async {
    final server = crmServer();
    final phone = Phone();
    await pumpScreen(
      tester,
      server,
      const LeadsListScreen(),
      role: AppRole.md,
      overrides: phone.overrides,
    );
    await _menu(tester, 'Website form');
    await tester.tap(find.byTooltip('Share: Chat widget'));
    await tester.pumpAndSettle();
    expect(phone.texts.single, startsWith('<script src="https://'));
    expect(phone.texts.single, endsWith('/embed.js" async></script>'));

    await tester.tap(find.text('QA Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No team').last);
    await tester.pumpAndSettle();
    expect(server.writes.single.method, 'PATCH');
    expect(server.sent(server.writes.single), {'default_team_id': null});
  });

  testWidgets('the md\'s list pulls a stale lead sheet', (tester) async {
    final server = crmServer()
      ..get('/api/import/sheets', {
        'url': 'https://docs.google.com/x',
        'last_synced_at': null,
      })
      ..routes['POST /api/import/sheets/sync'] = ((_) => (200, {'created': 2}));
    await pumpScreen(tester, server, const LeadsListScreen(), role: AppRole.md);
    expect(server.writes.single.path, '/api/import/sheets/sync');
    expect(server.queries('/api/leads'), hasLength(2));
  });
}
