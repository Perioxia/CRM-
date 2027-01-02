import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_form_screen.dart';

import 'harness.dart';

const _sale = '/api/purchase/sales/1';
const _doc = '/api/purchase/invoices/1';

Map<String, dynamic> _invoiceWith(String status) => {
  ...fixture('purchase_invoice'),
  'status': status,
};

void main() {
  testWidgets('monitoring shows metrics, alerts, error and empty', (
    tester,
  ) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.md, '/purchase-monitoring');
    expect(find.text('5 draft invoices need attention'), findsOneWidget);
    expect(find.text('Total invoices'), findsOneWidget);
    expect(find.byType(LineChart), findsOneWidget);
    // MD may watch but not open invoice management.
    expect(find.byTooltip('Invoices'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    server.on('GET /api/purchase/monitoring', {'detail': 'x'}, 500);
    await open(tester, server, AppRole.purchase, '/purchase-monitoring');
    expect(find.text('Retry'), findsOneWidget);
    server.on('GET /api/purchase/monitoring', {
      ...fixture('purchase_monitoring'),
      'alerts': <Object>[],
    });
    await tapOn(tester, find.text('Retry'));
    expect(find.text('No alerts'), findsOneWidget);
  });

  testWidgets('approvals list filters on the server and searches all rows', (
    tester,
  ) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.purchase, '/purchase-sales');
    expect(find.text('Neel Motors'), findsOneWidget);
    expect(find.text('Pending review'), findsWidgets);
    expect(find.widgetWithText(ChoiceChip, 'All (2)'), findsOneWidget);
    expect(
      find.widgetWithText(ChoiceChip, 'Pending review (2)'),
      findsOneWidget,
    );
    expect(find.widgetWithText(ChoiceChip, 'Approved (2)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Rejected (2)'), findsOneWidget);

    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Rejected (2)'));
    expect(server.requests.last.query['status'], 'Cancelled');

    await tester.enterText(find.byType(TextField), 'sahyadri');
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(server.requests.last.query['limit'], '500');
    expect(find.text('Sahyadri Clinic'), findsOneWidget);
    expect(find.text('Neel Motors'), findsNothing);

    server.on('GET /api/purchase/sales', {'sales': <Object>[], 'total': 0});
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'All (2)'));
    expect(find.text('Nothing to review'), findsOneWidget);
  });

  testWidgets('approve names the invoice and amount and runs once', (
    tester,
  ) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..replies['POST $_sale/approve'] = (_) => gate.future;
    await open(tester, server, AppRole.purchase, '/purchase-sales/1');
    await tapOn(tester, find.text('Approve'));
    expect(
      find.textContaining('DRAFT-661C3CED, ₹1,768.82, Sahyadri Clinic'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Cancel'));
    expect(server.writes, isEmpty);

    await tapOn(tester, find.text('Approve'));
    await tester.tap(inDialog('Approve'));
    await tester.pump(const Duration(seconds: 1));
    expect(enabled(tester, 'Approve'), isFalse);
    expect(enabled(tester, 'Reject'), isFalse);
    server.on('GET $_sale', {
      ...fixture('purchase_sale'),
      'status': 'Pending',
      'number': 'INV-001-0001',
    });
    gate.complete((200, {'message': 'ok'}));
    await tester.pumpAndSettle();
    expect(server.writes.single.body, isEmpty);
    expect(find.text('INV-001-0001'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
  });

  testWidgets('reject needs a reason and sends it as a query', (tester) async {
    final server = CatalogServer()
      ..on('POST $_sale/reject', {
        'detail': 'This order is already pending',
      }, 400);
    await open(tester, server, AppRole.md, '/purchase-sales/1');
    await tapOn(tester, find.text('Reject'));
    expect(enabled(tester, 'Cancel'), isTrue);
    final confirm = find.widgetWithText(FilledButton, 'Reject').last;
    expect(tester.widget<FilledButton>(confirm).enabled, isFalse);
    await type(tester, 'Reason', 'Wrong price');
    await tapOn(tester, confirm);
    expect(server.writes.single.query, {'reason': 'Wrong price'});
    expect(find.text('This order is already pending'), findsOneWidget);
    // Read again after the refusal, so the screen shows the true state.
    expect(server.sent('GET', _sale).length, 2);
  });

  testWidgets('invoice list shows the server summary', (tester) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.purchase, '/purchase-invoices');
    expect(find.text('Total Volume'), findsOneWidget);
    expect(find.text('5'), findsNWidgets(2));
    expect(find.text('Neel Motors'), findsOneWidget);
    await tapOn(tester, find.widgetWithText(ChoiceChip, 'Overdue'));
    expect(server.requests.last.query['status'], 'Overdue');
  });

  testWidgets('a draft can be sent and shows the server message', (
    tester,
  ) async {
    final server = CatalogServer()
      ..on('POST $_doc/send', {'message': 'Invoice 1 sent to client'});
    await open(tester, server, AppRole.purchase, '/purchase-invoice/1');
    expect(find.text('Mark paid'), findsNothing);
    await tapOn(tester, find.text('Send to client'));
    expect(
      find.textContaining('DRAFT-661C3CED, ₹1,768.82, Sahyadri Clinic'),
      findsOneWidget,
    );
    await tapOn(tester, inDialog('Send'));
    expect(server.writes.single.path, '$_doc/send');
    expect(find.text('Invoice 1 sent to client'), findsOneWidget);
    expect(server.sent('GET', _doc).length, 2);
  });

  for (final (status, button, confirm, action) in const [
    ('Draft', 'Send to client', 'Send', 'send'),
    ('Pending', 'Send reminder', 'Send reminder', 'send-reminder'),
  ]) {
    testWidgets('$action shows why no email went', (tester) async {
      const why = 'Email is not set up on this server, so nothing was sent.';
      final server = CatalogServer()
        ..on('GET $_doc', _invoiceWith(status))
        ..on('POST $_doc/$action', {'detail': why}, 503);
      await open(tester, server, AppRole.purchase, '/purchase-invoice/1');
      await tapOn(tester, find.text(button));
      await tapOn(tester, inDialog(confirm));
      expect(find.text(why), findsOneWidget);
      expect(find.text(button), findsOneWidget);
    });
  }

  for (final status in const ['Pending', 'Overdue']) {
    testWidgets('an approved $status invoice can be emailed', (tester) async {
      final server = CatalogServer()
        ..on('GET $_doc', _invoiceWith(status))
        ..on('POST $_doc/send', {'message': 'Emailed'});
      await open(tester, server, AppRole.purchase, '/purchase-invoice/1');
      await tapOn(tester, find.text('Send to client'));
      expect(find.textContaining('moves to Pending'), findsNothing);
      await tapOn(tester, inDialog('Send'));
      expect(server.writes.single.path, '$_doc/send');
      expect(find.text('Emailed'), findsOneWidget);
    });
  }

  testWidgets('mark paid sends date, method and reference once', (
    tester,
  ) async {
    final gate = Completer<Reply>();
    final server = CatalogServer()
      ..on('GET $_doc', _invoiceWith('Pending'))
      ..replies['POST $_doc/mark-paid'] = (_) => gate.future;
    await open(tester, server, AppRole.purchase, '/purchase-invoice/1');
    await tapOn(tester, find.text('Mark paid'));
    await type(tester, 'Reference / UTR Number', 'UTR9');
    await tapOn(tester, inDialog('Continue'));
    expect(
      find.textContaining('by Bank Transfer. It is recorded'),
      findsOneWidget,
    );
    await tester.tap(inDialog('Mark paid'));
    await tester.pump(const Duration(seconds: 1));
    expect(enabled(tester, 'Mark paid'), isFalse);
    expect(enabled(tester, 'Send reminder'), isFalse);
    server.on('GET $_doc', _invoiceWith('Paid'));
    gate.complete((200, {'message': 'Invoice 1 marked as paid'}));
    await tester.pumpAndSettle();

    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(server.writes.single.query, {
      'payment_date': '${now.year}-${two(now.month)}-${two(now.day)}',
      'payment_method': 'bank_transfer',
      'reference': 'UTR9',
    });
    expect(find.text('Mark paid'), findsNothing);
  });

  testWidgets('a reminder is confirmed first', (tester) async {
    final server = CatalogServer()
      ..on('GET $_doc', _invoiceWith('Overdue'))
      ..on('POST $_doc/send-reminder', {'message': 'Reminder done'});
    await open(tester, server, AppRole.purchase, '/purchase-invoice/1');
    await tapOn(tester, find.text('Send reminder'));
    expect(server.writes, isEmpty);
    await tapOn(tester, inDialog('Send reminder'));
    expect(server.writes.single.path, '$_doc/send-reminder');
    expect(find.text('Reminder done'), findsOneWidget);
  });

  testWidgets('a new draft sends tax only when typed', (tester) async {
    final server = CatalogServer()
      ..on('POST /api/purchase/invoices', {'id': 1});
    await open(tester, server, AppRole.purchase, '/purchase-invoices');
    await tapOn(tester, find.text('New invoice'));
    await tapOn(tester, find.text('Choose client'));
    await tapOn(tester, find.widgetWithText(ListTile, 'Neel Motors'));
    await type(tester, 'Description', 'Pipe');
    await type(tester, 'Unit price', '10.5');
    await type(tester, 'Tax amount (optional)', '1.89');
    await tapOn(tester, find.text('Create draft'));
    await tapOn(tester, inDialog('Create'));
    expect(server.writes.single.json, {
      'client_id': 4,
      'price_book_id': 1,
      'items': [
        {
          'description': 'Pipe',
          'quantity': 1,
          'unit_price': 10.5,
          'hsn': null,
          'product_id': null,
        },
      ],
      'tax': 1.89,
      'discount': 0,
      'due_days': 30,
    });
  });

  testWidgets('a failed price book load is shown, not skipped', (tester) async {
    final server = CatalogServer()
      ..on('GET /api/price-books', {'detail': 'x'}, 500);
    await open(tester, server, AppRole.purchase, '/purchase-invoices');
    await tapOn(tester, find.text('New invoice'));
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Choose client'), findsNothing);
  });

  testWidgets('InvoiceFormScreen locks client selector when client is pre-selected', (
    tester,
  ) async {
    final server = CatalogServer();
    await open(tester, server, AppRole.purchase, '/purchase-invoices');
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute(
        builder: (_) => const InvoiceFormScreen(
          client: ClientOption(id: 4, name: 'Neel Motors'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Neel Motors'),
    );
    expect(button.onPressed, isNull);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });
}
