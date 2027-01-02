import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/dashboard/presentation/sales_reports_screen.dart';
import 'package:perioxia_crm/features/insights/csv_share.dart';
import 'package:perioxia_crm/features/insights/presentation/md_custom_report_screen.dart';
import 'package:perioxia_crm/features/insights/presentation/saved_reports_screen.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

import 'support.dart';

Future<void> _open(
  WidgetTester tester,
  AdminServer server, {
  AppRole role = AppRole.md,
}) => pumpScreen(tester, const SavedReportsScreen(), server, role: role);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await scrollTo(tester, finder);
  await tapVisible(tester, finder);
}

void main() {
  testWidgets('running the selected report shows its figures', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.widgetWithText(ListTile, 'GST register'));
    await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Run selected'));
    await scrollTo(tester, find.text('Result: GST register'));
    await scrollTo(tester, find.text('CGST + SGST + IGST'));
    expect(server.sent.map((c) => c.path), contains('/api/reports/7/run'));
  });

  testWidgets('saving sends the name, type and filters', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await scrollTo(tester, find.widgetWithText(FilledButton, 'Save'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Name this report'),
      'March',
    );
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    expect(writes(server), [
      'POST /api/reports {"name":"March","report_type":"leads_invoices",'
          '"filters":{"start_date":null,"end_date":null,"group_by":"source",'
          '"source":null,"service_type":null}}',
    ]);
  });

  testWidgets('deleting a report names it first', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.byTooltip('Delete GST register'));
    expect(
      find.text('Delete GST register? Its dashboard widgets are removed too.'),
      findsOneWidget,
    );
    expect(writes(server), isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(writes(server), ['DELETE /api/reports/7']);
  });

  testWidgets('the CSV of the selected report is shared', (tester) async {
    final shared = <String>[];
    final server = reportServer();
    await pumpScreen(
      tester,
      ProviderScope(
        overrides: [
          csvSharerProvider.overrideWithValue(
            (file, _) async => shared.add(file.name),
          ),
        ],
        child: const SavedReportsScreen(),
      ),
      server,
      role: AppRole.manager,
    );
    await _tap(tester, find.widgetWithText(ListTile, 'GST register'));
    await tester.drag(find.byType(ListView).first, const Offset(0, 2000));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Download CSV'));
    expect(shared, ['report.csv']);
  });

  testWidgets('a manager can read and run but not change', (tester) async {
    await _open(tester, reportServer(), role: AppRole.manager);
    expect(find.widgetWithText(FilledButton, 'Save'), findsNothing);
    await scrollThrough(tester);
    expect(find.byTooltip('Remove widget'), findsNothing);
    expect(find.text('Scheduled email'), findsNothing);
    expect(find.text('Pin selected'), findsNothing);
  });

  testWidgets('pinning sends the report and how to show it', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.widgetWithText(ListTile, 'GST register'));
    await _tap(tester, find.text('Pin selected'));
    expect(writes(server), [
      'POST /api/dashboards/default/widgets '
          '{"saved_report_id":7,"visualization":"kpi"}',
    ]);
  });

  testWidgets('moving a widget writes the new order', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.byTooltip('Move down'));
    expect(writes(server), [
      'PATCH /api/dashboards/default/widgets/4 {"position":0}',
      'PATCH /api/dashboards/default/widgets/3 {"position":1}',
    ]);
  });

  testWidgets('removing a widget asks first', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.byTooltip('Remove widget'));
    expect(
      find.text('Remove Monthly leads from the company dashboard?'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(writes(server), ['DELETE /api/dashboards/default/widgets/3']);
  });

  testWidgets('the schedule is saved, and a refusal is shown', (tester) async {
    final server = reportServer();
    await _open(tester, server);
    await _tap(tester, find.text('Enable schedule'));
    server.failures['/api/settings/report-schedule'] = (
      400,
      'saved_report_id is required when schedule is enabled',
    );
    await _tap(tester, find.text('Save schedule'));
    expect(
      find.text('saved_report_id is required when schedule is enabled'),
      findsOneWidget,
    );
    expect(writes(server), [
      'PUT /api/settings/report-schedule '
          '{"enabled":true,"frequency":"weekly","saved_report_id":null}',
    ]);
  });

  testWidgets('the company report asks with its filters and saves them', (
    tester,
  ) async {
    final server = AdminServer({'/api/md/reports/custom': own('custom_report')})
      ..replies['/api/reports'] = {'id': 9};
    await pumpScreen(
      tester,
      const MdCustomReportScreen(),
      server,
      role: AppRole.md,
    );
    await tester.tap(find.text('All sources'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Referral').last);
    await tester.pumpAndSettle();
    expect(server.sent.last.query, 'source=Referral&group_by=source');
    await scrollTo(tester, find.widgetWithText(TextField, 'Name this report'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Name this report'),
      'Referrals',
    );
    await tapVisible(tester, find.text('Save report'));
    expect(writes(server), [
      'POST /api/reports {"name":"Referrals","report_type":"leads_invoices",'
          '"filters":{"start_date":null,"end_date":null,"group_by":"source",'
          '"source":"Referral","service_type":null}}',
    ]);
  });

  for (final (name, screen) in [
    ('saved reports', const SavedReportsScreen()),
    ('company report', const MdCustomReportScreen()),
  ]) {
    testWidgets('$name fits a small phone in Hindi, dark', (tester) async {
      await pumpScreen(
        tester,
        screen,
        reportServer()..routes['/api/md/reports/custom'] = own('custom_report'),
        role: AppRole.md,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
      );
      await scrollThrough(tester);
    });
  }

  testWidgets('a failed library load offers a retry', (tester) async {
    final server = reportServer()
      ..failures['/api/reports'] = (403, 'Not allowed for you');
    await _open(tester, server);
    await scrollTo(tester, find.text('Not allowed for you'));
    server.failures.clear();
    await tapVisible(tester, find.text('Retry'));
    await scrollTo(tester, find.widgetWithText(ListTile, 'GST register'));
  });

  testWidgets('pinned dashboard widgets show visualization badges', (
    tester,
  ) async {
    await _open(tester, reportServer());
    final kpiBadge = find.descendant(
      of: find.byType(StatusBadge),
      matching: find.text('KPI'),
    );
    final chartBadge = find.descendant(
      of: find.byType(StatusBadge),
      matching: find.text('Chart'),
    );
    await scrollTo(tester, kpiBadge);
    expect(kpiBadge, findsOneWidget);
    await scrollTo(tester, chartBadge);
    expect(chartBadge, findsOneWidget);
  });

  testWidgets('sales reports shows Active and Stalled KPI subtitles', (
    tester,
  ) async {
    final server = AdminServer({'/api/leads/dashboard': admin('leads_dashboard')});
    await pumpScreen(
      tester,
      const SalesReportsScreen(),
      server,
      role: AppRole.sales,
    );
    expect(find.text('In pipeline'), findsOneWidget);
    expect(find.text('No activity 14d+'), findsOneWidget);
  });
}
