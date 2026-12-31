import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/cases/presentation/cases_screen.dart';
import 'package:perioxia_crm/features/cases/presentation/client_cases_section.dart';

import '../sales/harness.dart';
import 'support.dart';

void main() {
  testWidgets('a rep sees cases and moves one along', (tester) async {
    final server = crmServer();
    await pumpScreen(tester, server, const CasesScreen());

    expect(find.text('ZZ case 8739012'), findsOneWidget);
    expect(find.textContaining('/c/'), findsOneWidget);
    expect(find.text('Disable form'), findsNothing);
    expect(find.byTooltip('Delete'), findsNothing);

    await tapInPage(tester, find.widgetWithText(ChoiceChip, 'Closed'));
    expect(server.writes.single.path, '/api/cases/1');
    expect(server.sent(server.writes.single), {'status': 'closed'});
    expect(tester.takeException(), isNull);
  });

  testWidgets('opening a case sends subject and details', (tester) async {
    final server = crmServer();
    await pumpScreen(tester, server, const CasesScreen());

    await tester.tap(find.text('New case'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Open case'));
    await tester.pumpAndSettle();
    expect(server.writes, isEmpty);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Broken panel');
    await tester.enterText(find.byType(TextField).at(1), 'Cracked');
    await tester.tap(find.widgetWithText(FilledButton, 'Open case'));
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.single), {
      'subject': 'Broken panel',
      'body': 'Cracked',
    });
  });

  testWidgets('the md confirms before deleting or closing the form', (
    tester,
  ) async {
    final server = crmServer();
    await pumpScreen(tester, server, const CasesScreen(), role: AppRole.md);

    await tapInPage(tester, find.text('Disable form'));
    expect(server.writes, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Disable form'));
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.single), {'is_active': false});

    await tapInPage(tester, find.byTooltip('Delete'));
    expect(find.textContaining('ZZ case 8739012"'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(server.writes.last.method, 'DELETE');
    expect(server.writes.last.path, '/api/cases/1');
  });

  testWidgets('cases: empty, then a refusal', (tester) async {
    final server = crmServer()..get('/api/cases', {'total': 0, 'items': []});
    await pumpScreen(tester, server, const CasesScreen());
    expect(find.text('No cases yet.'), findsOneWidget);

    server.get('/api/cases', {'detail': 'Not yours'}, 403);
    await pumpScreen(tester, server, const CasesScreen());
    await showInPage(tester, find.text('Not yours'));
    expect(find.text('Retry'), findsOneWidget);
  });

  testWidgets('a case opened on a client carries the client', (tester) async {
    final server = crmServer();
    await pumpScreen(
      tester,
      server,
      const Scaffold(body: ClientCasesSection(clientId: 1)),
    );
    await tester.tap(find.text('Cases'));
    await tester.pumpAndSettle();
    expect(server.queries('/api/cases').single, {'client_id': '1'});

    await tester.tap(find.text('Open case'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'S');
    await tester.enterText(find.byType(TextField).at(1), 'B');
    await tester.tap(find.widgetWithText(FilledButton, 'Open case'));
    await tester.pumpAndSettle();
    expect(server.sent(server.writes.single), {
      'subject': 'S',
      'body': 'B',
      'client_id': 1,
    });
  });
}
