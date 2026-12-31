import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/features/ai_assistant/tool_summary.dart';
import 'package:perioxia_crm/features/insights/web_paths.dart';

import 'support.dart';

void main() {
  test('saved reports and their filters parse', () {
    final reports = jsonRows(own('reports')['items'], SavedReport.fromJson);
    expect(reports.map((r) => r.type).toSet(), ReportType.values.toSet());
    final leads = reports.firstWhere((r) => r.type == ReportType.leadsInvoices);
    expect(leads.filters.groupBy, 'source');
  });

  test('every report type is worded for the screen', () {
    for (final (type, name) in [
      (ReportType.leadsInvoices, 'run_leads'),
      (ReportType.dealsPipeline, 'run_deals'),
      (ReportType.gstInvoices, 'run_gst'),
    ]) {
      final result = ReportResult.fromJson(type, own(name));
      expect(result.figures, hasLength(4), reason: name);
      expect(result.rows, isNotEmpty, reason: name);
    }
  });

  test('a result without its key figures is an error, not zeros', () {
    expect(
      () => ReportResult.fromJson(ReportType.gstInvoices, own('run_leads')),
      throwsA(isA<TypeError>()),
    );
  });

  test('filters are stored under the names the server reads', () {
    const filters = ReportFilters(
      startDate: '2026-01-01',
      source: 'Referral',
      product: 'Maintenance',
      status: 'Paid',
      groupBy: 'date',
    );
    expect(filters.toJson(ReportType.leadsInvoices), {
      'start_date': '2026-01-01',
      'end_date': null,
      'group_by': 'date',
      'source': 'Referral',
      'service_type': 'Maintenance',
    });
    expect(filters.toJson(ReportType.gstInvoices), {
      'start_date': '2026-01-01',
      'end_date': null,
      'group_by': 'date',
      'status': 'Paid',
    });
  });

  test('dashboard, schedule, onboarding and client summary parse', () {
    expect(
      jsonRows(own('dashboard')['widgets'], DashboardWidgetRow.fromJson),
      hasLength(2),
    );
    expect(ReportSchedule.fromJson(own('schedule')).enabled, isFalse);
    expect(Onboarding.fromJson(own('onboarding')).steps, hasLength(7));
    expect(MdClientSummary.fromJson(own('md_clients')).retention, 100);
  });

  test('the MD dashboard carries its chart series', () {
    final dashboard = MdDashboard.fromJson(admin('md_dashboard'));
    expect(dashboard.momentum, isNotEmpty);
    expect(dashboard.clientGrowth, isNotEmpty);
    expect(dashboard.kpis.first.route, '/md/revenue');
    expect(appPathFor(dashboard.kpis.first.route), '/revenue');
    expect(appPathFor('/md/dashboard'), isNull);
  });

  test('a tool result is summed up in plain words', () {
    final lines = summarizeTool(
      'revenue_summary',
      {'period': 'month'},
      {
        'invoice_count': 2,
        'billed_revenue': 150000,
        'paid_revenue': 0,
        'pending_revenue': 150000,
        'overdue_revenue': 0,
      },
    );
    expect(lines.first.$2, {'period': 'Month', 'count': '2'});
    expect(lines.last.$2['billed'], '1,50,000');
    expect(summarizeTool('get_best_manager', {}, {}).single.$2, isEmpty);
    expect(summarizeTool('unknown_tool', {}, {}), isEmpty);
  });
}
