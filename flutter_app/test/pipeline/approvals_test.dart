import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_approvals_screen.dart';

import '../admin/harness.dart';
import 'support.dart' as pipeline;

const _pending = {
  'quotes': [
    {
      'id': 7,
      'quote_number': 'QUO-7',
      'client_name': 'Neel Motors',
      'project': 'Roof',
      'total': '944.00',
      'deal_id': null,
    },
  ],
  'quotes_total': 1,
  'deals': [
    {'id': 3, 'title': 'Big job', 'client_name': null, 'amount': '75000'},
  ],
  'deals_total': 1,
};

void main() {
  testWidgets('an admin decides quotes and deals from Approvals', (
    tester,
  ) async {
    final server = AdminServer({'/api/approvals/pending': _pending});
    await pumpScreen(
      tester,
      const AdminApprovalsScreen(tab: 'quotes'),
      server,
      role: AppRole.admin,
    );
    expect(find.text('QUO-7'), findsOneWidget);
    // Admins cannot open the quote screen.
    expect(pipeline.button('Quotation'), findsNothing);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Deals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject').last);
    await tester.pumpAndSettle();
    expect(server.writes.map((call) => '${call.method} ${call.path}'), [
      'POST /api/quotes/7/approve',
      'POST /api/deals/3/reject',
    ]);
  });
}
