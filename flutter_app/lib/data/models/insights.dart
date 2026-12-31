import 'dart:typed_data';

import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of onboarding, the report endpoints and the MD client summary.
/// Required keys are cast without a fallback, so a response that lost one is
/// shown as an error.

class Onboarding {
  const Onboarding({required this.complete, required this.steps});

  /// True once the steps are done or someone dismissed the list.
  final bool complete;
  final List<({String key, String label, bool done})> steps;

  factory Onboarding.fromJson(Map<String, dynamic> json) => Onboarding(
    complete: json['complete'] as bool,
    steps: jsonRows(
      json['steps'],
      (s) => (
        key: s['key'] as String,
        label: s['label'] as String,
        done: s['done'] as bool,
      ),
    ),
  );
}

/// A CSV the server produced, under the name it gave.
typedef CsvFile = ({Uint8List bytes, String name});

enum ReportType {
  leadsInvoices('leads_invoices', 'Leads & invoices'),
  dealsPipeline('deals_pipeline', 'Deals pipeline'),
  gstInvoices('gst_invoices', 'GST invoices');

  const ReportType(this.wire, this.label);

  final String wire;

  /// English source string.
  final String label;

  static ReportType of(String wire) => values.firstWhere((t) => t.wire == wire);
}

/// The product lines and lead sources both report builders offer, as on the web.
const reportSources = [
  'Website',
  'Referral',
  'Cold Call',
  'Partner',
  'Organic Search',
  'Other',
];
const reportProducts = [
  'Solar Installation',
  'Battery Storage',
  'Maintenance',
  'Commercial',
  'Upgrades',
];
const reportStatuses = ['Draft', 'Sent', 'Paid', 'Overdue', 'Cancelled'];

/// The filter form of a report. Dates are `YYYY-MM-DD`; null means all.
class ReportFilters {
  const ReportFilters({
    this.startDate,
    this.endDate,
    this.source,
    this.product,
    this.status,
    this.pipelineId,
    required this.groupBy,
  });

  factory ReportFilters.empty(ReportType type) => ReportFilters(
    groupBy: switch (type) {
      ReportType.dealsPipeline => 'stage',
      ReportType.gstInvoices => 'date',
      ReportType.leadsInvoices => 'source',
    },
  );

  /// The `filters` of a saved report, which the server normalised.
  factory ReportFilters.fromJson(Map<String, dynamic> json, ReportType type) =>
      ReportFilters(
        startDate: json['start_date'] as String?,
        endDate: json['end_date'] as String?,
        source: json['source'] as String?,
        product: json['service_type'] as String?,
        status: json['status'] as String?,
        pipelineId: json['pipeline_id'] as int?,
        groupBy:
            json['group_by'] as String? ?? ReportFilters.empty(type).groupBy,
      );

  final String? startDate;
  final String? endDate;
  final String? source;
  final String? product;
  final String? status;
  final int? pipelineId;
  final String groupBy;

  ReportFilters copyWith({
    String? Function()? startDate,
    String? Function()? endDate,
    String? Function()? source,
    String? Function()? product,
    String? Function()? status,
    String? groupBy,
  }) => ReportFilters(
    startDate: startDate == null ? this.startDate : startDate(),
    endDate: endDate == null ? this.endDate : endDate(),
    source: source == null ? this.source : source(),
    product: product == null ? this.product : product(),
    status: status == null ? this.status : status(),
    pipelineId: pipelineId,
    groupBy: groupBy ?? this.groupBy,
  );

  /// The body `POST /api/reports` stores.
  Map<String, dynamic> toJson(ReportType type) => {
    'start_date': startDate,
    'end_date': endDate,
    'group_by': groupBy,
    if (type == ReportType.leadsInvoices) ...{
      'source': source,
      'service_type': product,
    },
    if (type == ReportType.gstInvoices) 'status': status,
    if (type == ReportType.dealsPipeline) 'pipeline_id': pipelineId,
  };
}

class SavedReport {
  const SavedReport({
    required this.id,
    required this.name,
    required this.type,
    required this.filters,
  });

  final int id;
  final String name;
  final ReportType type;
  final ReportFilters filters;

  factory SavedReport.fromJson(Map<String, dynamic> json) {
    final type = ReportType.of(json['report_type'] as String);
    return SavedReport(
      id: json['id'] as int,
      name: json['name'] as String,
      type: type,
      filters: ReportFilters.fromJson(jsonObject(json['filters']), type),
    );
  }
}

/// A `leads_invoices` result: the MD's custom report and that saved type.
class LeadReport {
  const LeadReport({
    required this.revenue,
    required this.invoices,
    required this.leads,
    required this.converted,
    required this.chart,
    required this.rows,
  });

  final num revenue;
  final int invoices;
  final int leads;
  final int converted;
  final List<({String name, int leads, num revenue})> chart;
  final List<
    ({
      String id,
      String client,
      String date,
      String source,
      String product,
      String status,
      num amount,
    })
  >
  rows;

  int get winRate => leads > 0 ? (converted * 100 / leads).round() : 0;

  factory LeadReport.fromJson(Map<String, dynamic> json) {
    final kpis = jsonObject(json['kpis']);
    return LeadReport(
      revenue: kpis['totalRevenue'] as num,
      invoices: kpis['totalInvoices'] as int,
      leads: kpis['totalLeads'] as int,
      converted: kpis['convertedLeads'] as int,
      chart: jsonRows(
        json['chartData'],
        (c) => (
          name: c['name'] as String,
          leads: c['leads'] as int,
          revenue: c['revenue'] as num,
        ),
      ),
      rows: jsonRows(
        json['gridData'],
        (r) => (
          id: r['id'] as String,
          client: r['client'] as String,
          date: r['date'] as String,
          source: r['source'] as String,
          product: r['service_type'] as String,
          status: r['status'] as String,
          amount: r['amount'] as num,
        ),
      ),
    );
  }
}

class PipelineReport {
  const PipelineReport({
    required this.openDeals,
    required this.openValue,
    required this.weighted,
    required this.wonValue,
    required this.chart,
    required this.rows,
  });

  final int openDeals;
  final num openValue;
  final num weighted;
  final num wonValue;
  final List<({String name, int deals})> chart;
  final List<
    ({String title, String client, String stage, int probability, num amount})
  >
  rows;

  factory PipelineReport.fromJson(Map<String, dynamic> json) {
    final kpis = jsonObject(json['kpis']);
    return PipelineReport(
      openDeals: kpis['openDeals'] as int,
      openValue: kpis['openValue'] as num,
      weighted: kpis['weightedForecast'] as num,
      wonValue: kpis['wonValue'] as num,
      chart: jsonRows(
        json['chartData'],
        (c) => (name: c['name'] as String, deals: c['deals'] as int),
      ),
      rows: jsonRows(
        json['gridData'],
        (r) => (
          title: r['title'] as String,
          client: r['client'] as String,
          stage: r['stage'] as String,
          probability: r['probability'] as int,
          amount: r['amount'] as num,
        ),
      ),
    );
  }
}

class GstReport {
  const GstReport({
    required this.invoices,
    required this.taxable,
    required this.tax,
    required this.total,
    required this.chart,
    required this.rows,
  });

  final int invoices;
  final num taxable;

  /// CGST, SGST and IGST together.
  final num tax;
  final num total;
  final List<({String name, int invoices})> chart;
  final List<
    ({
      String invoice,
      String client,
      String gstin,
      num cgst,
      num sgst,
      num igst,
      num total,
    })
  >
  rows;

  factory GstReport.fromJson(Map<String, dynamic> json) {
    final kpis = jsonObject(json['kpis']);
    return GstReport(
      invoices: kpis['totalInvoices'] as int,
      taxable: kpis['totalTaxable'] as num,
      tax:
          (kpis['totalCgst'] as num) +
          (kpis['totalSgst'] as num) +
          (kpis['totalIgst'] as num),
      total: kpis['totalAmount'] as num,
      chart: jsonRows(
        json['chartData'],
        (c) => (name: c['name'] as String, invoices: c['invoices'] as int),
      ),
      rows: jsonRows(
        json['gridData'],
        (r) => (
          invoice: r['invoice'] as String,
          client: r['client'] as String,
          gstin: r['buyer_gstin'] as String,
          cgst: r['cgst'] as num,
          sgst: r['sgst'] as num,
          igst: r['igst'] as num,
          total: r['total'] as num,
        ),
      ),
    );
  }
}

/// A run of any report type, worded for the screen. Labels are English source
/// strings.
class ReportResult {
  const ReportResult({
    required this.figures,
    required this.bars,
    required this.rows,
  });

  final List<({String label, String value})> figures;
  final List<({String name, int count})> bars;
  final List<({String title, String detail, num amount})> rows;

  factory ReportResult.fromJson(ReportType type, Map<String, dynamic> json) {
    switch (type) {
      case ReportType.leadsInvoices:
        final report = LeadReport.fromJson(json);
        return ReportResult(
          figures: [
            (label: 'Revenue', value: formatInr(report.revenue)),
            (label: 'Leads', value: '${report.leads}'),
            (
              label: 'Converted',
              value: '${report.converted} (${report.winRate}%)',
            ),
            (label: 'Invoices', value: '${report.invoices}'),
          ],
          bars: [for (final c in report.chart) (name: c.name, count: c.leads)],
          rows: [
            for (final r in report.rows)
              (
                title: '${r.id} · ${r.client}',
                detail: '${formatDate(r.date)} · ${r.status}',
                amount: r.amount,
              ),
          ],
        );
      case ReportType.dealsPipeline:
        final report = PipelineReport.fromJson(json);
        return ReportResult(
          figures: [
            (label: 'Open deals', value: '${report.openDeals}'),
            (label: 'Open value', value: formatInr(report.openValue)),
            (label: 'Weighted forecast', value: formatInr(report.weighted)),
            (label: 'Won value', value: formatInr(report.wonValue)),
          ],
          bars: [for (final c in report.chart) (name: c.name, count: c.deals)],
          rows: [
            for (final r in report.rows)
              (
                title: r.title,
                detail: '${r.client} · ${r.stage} · ${r.probability}%',
                amount: r.amount,
              ),
          ],
        );
      case ReportType.gstInvoices:
        final report = GstReport.fromJson(json);
        return ReportResult(
          figures: [
            (label: 'Invoices', value: '${report.invoices}'),
            (label: 'Taxable', value: formatInr(report.taxable)),
            (label: 'CGST + SGST + IGST', value: formatInr(report.tax)),
            (label: 'Total', value: formatInr(report.total)),
          ],
          bars: [
            for (final c in report.chart) (name: c.name, count: c.invoices),
          ],
          rows: [
            for (final r in report.rows)
              (
                title: '${r.invoice} · ${r.client}',
                detail:
                    'GSTIN ${r.gstin.isEmpty ? '—' : r.gstin} · '
                    'CGST ${formatInr(r.cgst)} · SGST ${formatInr(r.sgst)} · '
                    'IGST ${formatInr(r.igst)}',
                amount: r.total,
              ),
          ],
        );
    }
  }
}

class DashboardWidgetRow {
  const DashboardWidgetRow({
    required this.id,
    required this.reportId,
    required this.visualization,
    required this.position,
    required this.type,
    required this.reportName,
    this.title,
  });

  final int id;
  final int reportId;

  /// `kpi`, `chart` or `table`.
  final String visualization;
  final int position;
  final ReportType type;
  final String reportName;
  final String? title;

  factory DashboardWidgetRow.fromJson(Map<String, dynamic> json) {
    final report = jsonObject(json['report']);
    return DashboardWidgetRow(
      id: json['id'] as int,
      reportId: json['saved_report_id'] as int,
      visualization: json['visualization'] as String,
      position: json['position'] as int,
      type: ReportType.of(report['report_type'] as String),
      reportName: report['name'] as String,
      title: json['title'] as String?,
    );
  }
}

/// The company's one dashboard, widgets in the server's order.
typedef ReportDashboard = ({String name, List<DashboardWidgetRow> widgets});

class ReportSchedule {
  const ReportSchedule({
    required this.enabled,
    this.frequency,
    this.reportId,
    this.lastSentAt,
  });

  final bool enabled;

  /// `daily` or `weekly`.
  final String? frequency;
  final int? reportId;
  final String? lastSentAt;

  factory ReportSchedule.fromJson(Map<String, dynamic> json) => ReportSchedule(
    enabled: json['enabled'] as bool,
    frequency: json['frequency'] as String?,
    reportId: json['saved_report_id'] as int?,
    lastSentAt: json['last_sent_at'] as String?,
  );
}

/// `GET /api/md/clients`, without the roster, which is paged from `/clients`.
class MdClientSummary {
  const MdClientSummary({
    required this.total,
    required this.active,
    required this.growth,
    required this.health,
  });

  final int total;
  final int active;
  final List<({String month, int clients})> growth;
  final List<({String name, int count})> health;

  /// Share of clients not churned, as the web works it out.
  double get retention {
    final churned = health
        .where((h) => h.name == 'Churned')
        .fold(0, (sum, h) => sum + h.count);
    return total > 0 ? (total - churned) * 100 / total : 0;
  }

  factory MdClientSummary.fromJson(Map<String, dynamic> json) {
    final summary = jsonObject(json['summary']);
    return MdClientSummary(
      total: summary['total'] as int,
      active: summary['active'] as int,
      growth: jsonRows(
        json['growthTrend'],
        (g) => (month: g['date'] as String, clients: g['value'] as int),
      ),
      health: jsonRows(
        json['healthDistribution'],
        (h) => (name: h['name'] as String, count: h['value'] as int),
      ),
    );
  }
}
