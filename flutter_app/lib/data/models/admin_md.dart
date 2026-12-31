import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of `/api/md/*`. Required keys are cast without a fallback, so a
/// response that lost one is shown as an error.

class MdDashboard {
  const MdDashboard({
    required this.kpis,
    required this.stages,
    required this.invoiceHealth,
    required this.brief,
    required this.trends,
  });

  final List<({String label, String value})> kpis;
  final List<({String stage, int count})> stages;
  final List<({String name, int count})> invoiceHealth;
  final List<({String title, String summary})> brief;
  final List<({String name, String delta})> trends;

  factory MdDashboard.fromJson(Map<String, dynamic> json) => MdDashboard(
    kpis: jsonRows(
      json['kpis'],
      (k) => (label: k['label'] as String, value: k['value'] as String),
    ),
    stages: jsonRows(
      jsonObject(json['pipelineSummary'])['stageDistribution'],
      (s) => (stage: s['stage'] as String, count: s['count'] as int),
    ),
    invoiceHealth: jsonRows(
      jsonObject(json['financeSnapshot'])['invoiceHealth'],
      (i) => (name: i['name'] as String, count: i['value'] as int),
    ),
    brief: jsonRows(
      json['aiBrief'],
      (b) => (title: b['title'] as String, summary: b['summary'] as String),
    ),
    trends: jsonRows(
      json['trendWatchlist'],
      (t) => (name: t['name'] as String, delta: t['delta'] as String),
    ),
  );
}

class MdRevenue {
  const MdRevenue({
    required this.kpis,
    required this.insight,
    required this.weeks,
    required this.risks,
  });

  final List<({String label, String value, String? change})> kpis;
  final String insight;
  final List<({String period, String revenue, String delta})> weeks;
  final List<({String signal, String severity, String metric, String detected})>
  risks;

  factory MdRevenue.fromJson(Map<String, dynamic> json) => MdRevenue(
    kpis: jsonRows(
      json['kpis'],
      (k) => (
        label: k['label'] as String,
        value: k['value'] as String,
        change: k['change'] as String?,
      ),
    ),
    insight: json['trendInsight'] as String,
    weeks: jsonRows(
      json['summaryTable'],
      (w) => (
        period: w['period'] as String,
        revenue: w['revenue'] as String,
        delta: w['delta'] as String,
      ),
    ),
    risks: jsonRows(
      json['risks'],
      (r) => (
        signal: r['signal'] as String,
        severity: r['severity'] as String,
        metric: r['metric'] as String,
        detected: r['detected'] as String,
      ),
    ),
  );
}

class MdTeam {
  const MdTeam({
    required this.id,
    required this.name,
    required this.manager,
    required this.salesCount,
    required this.leads,
    required this.converted,
    required this.conversionRate,
    required this.revenue,
    required this.orders,
    required this.members,
  });

  final int id;
  final String name;

  /// The server sends `Unassigned` for a team without one.
  final String manager;
  final int salesCount;
  final int leads;
  final int converted;
  final num conversionRate;
  final num revenue;
  final int orders;
  final List<({String name, String role})> members;

  factory MdTeam.fromJson(Map<String, dynamic> json) => MdTeam(
    id: json['id'] as int,
    name: json['name'] as String,
    manager: json['manager'] as String,
    salesCount: json['member_count'] as int,
    leads: json['total_leads'] as int,
    converted: json['converted_leads'] as int,
    conversionRate: json['conversion_rate'] as num,
    revenue: json['revenue'] as num,
    orders: json['order_count'] as int,
    members: jsonRows(
      json['members'],
      (m) => (name: m['full_name'] as String, role: m['role'] as String),
    ),
  );
}

/// A row of the employee lookup, where `id` is the printed employee code.
class MdEmployee {
  const MdEmployee({
    required this.id,
    required this.code,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    this.team,
  });

  final int id;
  final String code;
  final String name;
  final String email;
  final String role;
  final String status;
  final String? team;

  factory MdEmployee.fromJson(Map<String, dynamic> json) => MdEmployee(
    id: json['user_id'] as int,
    code: json['id'] as String,
    name: json['name'] as String,
    email: json['email'] as String,
    role: (json['role'] as String).toLowerCase(),
    status: json['status'] as String,
    team: json['team'] as String?,
  );
}

class MdEmployeeDetail {
  const MdEmployeeDetail({
    required this.employee,
    required this.phone,
    required this.leads,
    required this.converted,
    required this.teamLeads,
    required this.teamConverted,
    required this.teamAverage,
  });

  final MdEmployee employee;
  final String? phone;
  final int leads;
  final int converted;
  final int teamLeads;
  final int teamConverted;
  final num teamAverage;

  factory MdEmployeeDetail.fromJson(Map<String, dynamic> json) {
    final person = jsonObject(json['employee']);
    final own = jsonObject(json['performance']);
    final team = jsonObject(json['team_performance']);
    return MdEmployeeDetail(
      employee: MdEmployee(
        id: person['id'] as int,
        code: person['formatted_id'] as String,
        name: person['name'] as String,
        email: person['email'] as String,
        role: (person['role'] as String).toLowerCase(),
        status: person['status'] as String,
        team: person['team'] as String?,
      ),
      phone: person['phone'] as String?,
      leads: own['leads'] as int,
      converted: own['converted'] as int,
      teamLeads: team['leads'] as int,
      teamConverted: team['converted'] as int,
      teamAverage: team['avg_leads_per_member'] as num,
    );
  }
}

class MdInvoice {
  const MdInvoice({
    required this.id,
    required this.number,
    required this.client,
    required this.salesRep,
    required this.amount,
    required this.status,
    required this.paymentStatus,
    this.dueDate,
  });

  final int id;
  final String number;
  final String client;
  final String salesRep;

  /// Already worded by the server, e.g. `₹8,844.10`.
  final String amount;
  final String status;
  final String paymentStatus;
  final String? dueDate;

  factory MdInvoice.fromJson(Map<String, dynamic> json) => MdInvoice(
    id: json['db_id'] as int,
    number: json['id'] as String,
    client: json['client'] as String,
    salesRep: json['sales_rep_name'] as String,
    amount: json['amount'] as String,
    status: json['status'] as String,
    paymentStatus: json['paymentStatus'] as String,
    dueDate: json['dueDate'] as String?,
  );
}

class MdClient {
  const MdClient({
    required this.id,
    required this.name,
    this.company,
    this.owner,
  });

  final int id;
  final String name;
  final String? company;
  final String? owner;

  /// A row of `GET /api/clients`.
  factory MdClient.fromJson(Map<String, dynamic> json) => MdClient(
    id: json['id'] as int,
    name: json['name'] as String,
    company: json['company'] as String?,
    owner: json['assigned_to_name'] as String?,
  );
}

class MdPoints {
  const MdPoints({
    required this.people,
    required this.totalPoints,
    required this.totalBonus,
    required this.topPerformer,
  });

  final List<MdPointsRow> people;
  final int totalPoints;
  final num totalBonus;
  final String topPerformer;
}

class MdPointsRow {
  const MdPointsRow({
    required this.code,
    required this.name,
    required this.role,
    required this.points,
    required this.tier,
    required this.bonus,
  });

  final String code;
  final String name;
  final String role;
  final int points;
  final String tier;
  final num bonus;

  factory MdPointsRow.fromJson(Map<String, dynamic> json) => MdPointsRow(
    code: json['id'] as String,
    name: json['name'] as String,
    role: json['role'] as String,
    points: json['points'] as int,
    tier: json['tier'] as String,
    bonus: json['bonus_amount'] as num,
  );
}

class MdLeader {
  const MdLeader({
    required this.name,
    required this.email,
    required this.converted,
    required this.leads,
    required this.conversionRate,
    required this.revenue,
  });

  final String name;
  final String email;
  final int converted;
  final int leads;
  final num conversionRate;
  final num revenue;

  factory MdLeader.fromJson(Map<String, dynamic> json) => MdLeader(
    name: json['name'] as String,
    email: json['email'] as String,
    converted: json['converted_leads'] as int,
    leads: json['total_leads'] as int,
    conversionRate: json['conversion_rate'] as num,
    revenue: json['revenue'] as num,
  );
}

({String title, String evidence}) _insight(Map<String, dynamic> json) => (
  title: json['title'] as String,
  evidence: (json['evidence'] as List).join(', '),
);

class MdSales {
  const MdSales({
    required this.total,
    required this.active,
    required this.won,
    required this.winRate,
    required this.observation,
    required this.teams,
    required this.insights,
  });

  final int total;
  final int active;
  final int won;
  final num winRate;
  final String observation;
  final List<({String team, int leads, int won, num winRate})> teams;
  final List<({String title, String evidence})> insights;

  factory MdSales.fromJson(Map<String, dynamic> json) {
    final summary = jsonObject(json['summary']);
    return MdSales(
      total: summary['total_deals'] as int,
      active: summary['active'] as int,
      won: summary['won'] as int,
      winRate: summary['win_rate'] as num,
      observation: json['trendObservation'] as String,
      teams: jsonRows(
        json['team_performance'],
        (t) => (
          team: t['team'] as String,
          leads: t['leads'] as int,
          won: t['won'] as int,
          winRate: t['win_rate'] as num,
        ),
      ),
      insights: jsonRows(json['aiInsights'], _insight),
    );
  }
}

class MdMonitoring {
  const MdMonitoring({
    required this.alerts,
    required this.teams,
    required this.notes,
  });

  final List<({String title, String message, String severity})> alerts;
  final List<({String team, int leads})> teams;
  final List<({String title, String evidence})> notes;

  factory MdMonitoring.fromJson(Map<String, dynamic> json) => MdMonitoring(
    alerts: jsonRows(
      json['alerts'],
      (a) => (
        title: a['title'] as String,
        message: a['message'] as String,
        severity: a['severity'] as String,
      ),
    ),
    teams: jsonRows(
      json['team_status'],
      (t) => (team: t['team'] as String, leads: t['leads'] as int),
    ),
    notes: jsonRows(json['ai_interpretation'], _insight),
  );
}
