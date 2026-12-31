import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../admin/harness.dart';

export '../admin/harness.dart' show AdminServer, pumpScreen, tapVisible;

Map<String, dynamic> read(String folder, String name) =>
    jsonDecode(File('test/$folder/fixtures/$name.json').readAsStringSync())
        as Map<String, dynamic>;

Map<String, dynamic> own(String name) => read('insights', name);
Map<String, dynamic> admin(String name) => read('admin', name);

/// The writes the app sent, one line each.
List<String> writes(AdminServer server) => [
  for (final call in server.writes)
    [
      '${call.method} ${call.path}',
      if (call.body != null) jsonEncode(call.body),
    ].join(' '),
];

/// The saved reports, their runs, the dashboard and the schedule.
AdminServer reportServer() => AdminServer({
  '/api/reports': own('reports'),
  '/api/reports/5/run': own('run_leads'),
  '/api/reports/6/run': own('run_deals'),
  '/api/reports/7/run': own('run_gst'),
  '/api/reports/7/csv': 'Invoice,Total',
  '/api/dashboards/default': own('dashboard'),
  '/api/settings/report-schedule': own('schedule'),
})..replies['/api/reports'] = {'id': 9};

/// Scrolls the whole page so that every row is laid out at least once.
Future<void> scrollThrough(WidgetTester tester) async {
  final page = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  for (var i = 0; i < 30 && page.evaluate().isNotEmpty; i++) {
    await tester.drag(page.first, const Offset(0, -450), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

/// Scrolls the page down until [finder] is built, then brings it into view.
Future<void> scrollTo(WidgetTester tester, Finder finder) async {
  final page = find.byWidgetPredicate(
    (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
  );
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.drag(page.first, const Offset(0, -150), warnIfMissed: false);
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}
