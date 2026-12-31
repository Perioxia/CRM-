import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

/// Models of `/api/manager/*`. Required keys are cast without a fallback, so a
/// response that lost one is shown as an error.

class ManagerDashboard {
  const ManagerDashboard({
    required this.totalLeads,
    required this.closedDeals,
    required this.conversionRate,
    required this.members,
    required this.overdueTasks,
    required this.invoiced,
    required this.paid,
    required this.outstanding,
  });

  final int totalLeads;
  final int closedDeals;
  final num conversionRate;
  final List<({int id, String name, int active, int converted})> members;
  final List<({String title, DateTime? due})> overdueTasks;

  /// Invoice totals the server adds up over the team's clients.
  final num invoiced;
  final num paid;
  final num outstanding;

  /// [dashboard] is `/manager/dashboard`; [money] is `/leads/dashboard`.
  factory ManagerDashboard.fromJson(
    Map<String, dynamic> dashboard,
    Map<String, dynamic> money,
  ) {
    final metrics = jsonObject(dashboard['metrics']);
    final revenue = jsonObject(money['metrics']);
    return ManagerDashboard(
      totalLeads: metrics['total_team_leads'] as int,
      closedDeals: metrics['closed_deals'] as int,
      conversionRate: metrics['team_conversion_rate'] as num,
      members: jsonRows(
        dashboard['team_members'],
        (m) => (
          id: m['id'] as int,
          name: m['name'] as String,
          active: m['leads_active'] as int,
          converted: m['leads_converted'] as int,
        ),
      ),
      overdueTasks: jsonRows(
        dashboard['priority_tasks'],
        (t) => (title: t['title'] as String, due: parseApiDate(t['dueDate'])),
      ),
      invoiced: revenue['total_revenue'] as num,
      paid: revenue['paid_revenue'] as num,
      outstanding: revenue['outstanding_revenue'] as num,
    );
  }
}

/// A sales executive of the active team: the roster row plus its workload.
class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    required this.email,
    required this.leadCount,
    required this.orderCount,
    this.lastActive,
    this.presence,
    this.pendingTasks,
    this.overdueTasks,
  });

  final int id;
  final String name;
  final String email;
  final int leadCount;
  final int orderCount;
  final DateTime? lastActive;

  /// `online`, `away` or `offline`.
  final String? presence;
  final int? pendingTasks;
  final int? overdueTasks;
}

class TeamOverview {
  const TeamOverview({
    required this.members,
    required this.total,
    required this.online,
    required this.offline,
  });

  final List<TeamMember> members;
  final int total;
  final int online;
  final int offline;

  /// [team] is `/manager/team`; [monitoring] is `/manager/monitoring`.
  factory TeamOverview.fromJson(
    Map<String, dynamic> team,
    Map<String, dynamic> monitoring,
  ) {
    final summary = jsonObject(monitoring['team_summary']);
    final workload = {
      for (final row in jsonRows(monitoring['team_members'], (m) => m))
        row['id'] as int: (
          presence: row['status'] as String,
          pending: row['pending_tasks'] as int,
          overdue: row['overdue_tasks'] as int,
        ),
    };
    return TeamOverview(
      total: summary['total_members'] as int,
      online: summary['online'] as int,
      offline: summary['offline'] as int,
      members: jsonRows(team['team'], (m) {
        final id = m['id'] as int;
        return TeamMember(
          id: id,
          name: m['full_name'] as String,
          email: m['email'] as String,
          leadCount: m['lead_count'] as int,
          orderCount: m['order_count'] as int,
          lastActive: parseApiDate(m['last_active']),
          presence: workload[id]?.presence,
          pendingTasks: workload[id]?.pending,
          overdueTasks: workload[id]?.overdue,
        );
      }),
    );
  }
}

class MemberPerformance {
  const MemberPerformance({
    required this.name,
    required this.email,
    required this.joined,
    required this.leads,
    required this.converted,
    required this.lost,
    required this.conversionRate,
    required this.orders,
    required this.orderValue,
    required this.paidValue,
    required this.tasksCompleted,
    required this.tasksPending,
  });

  final String name;
  final String email;
  final DateTime? joined;
  final int leads;
  final int converted;
  final int lost;
  final num conversionRate;
  final int orders;
  final num orderValue;
  final num paidValue;
  final int tasksCompleted;
  final int tasksPending;

  factory MemberPerformance.fromJson(Map<String, dynamic> json) {
    final member = jsonObject(json['member']);
    final metrics = jsonObject(json['metrics']);
    final leads = jsonObject(metrics['leads']);
    final orders = jsonObject(metrics['orders']);
    final tasks = jsonObject(metrics['tasks']);
    return MemberPerformance(
      name: member['full_name'] as String,
      email: member['email'] as String,
      joined: parseApiDate(member['created_at']),
      leads: leads['total'] as int,
      converted: leads['converted'] as int,
      lost: leads['lost'] as int,
      conversionRate: leads['conversion_rate'] as num,
      orders: orders['total_count'] as int,
      orderValue: orders['total_value'] as num,
      paidValue: orders['paid_value'] as num,
      tasksCompleted: tasks['completed'] as int,
      tasksPending: tasks['pending'] as int,
    );
  }
}

class ManagerReport {
  const ManagerReport({
    required this.leads,
    required this.converted,
    required this.conversionRate,
    required this.revenue,
    required this.members,
  });

  final int leads;
  final int converted;
  final num conversionRate;
  final num revenue;
  final List<({int id, String name, int leads, int converted})> members;

  factory ManagerReport.fromJson(Map<String, dynamic> json) {
    final totals = jsonObject(json['team_totals']);
    return ManagerReport(
      leads: totals['leads_created'] as int,
      converted: totals['leads_converted'] as int,
      conversionRate: totals['conversion_rate'] as num,
      revenue: totals['revenue'] as num,
      members: jsonRows(
        json['member_breakdown'],
        (m) => (
          id: m['id'] as int,
          name: m['name'] as String,
          leads: m['leads'] as int,
          converted: m['converted'] as int,
        ),
      ),
    );
  }
}

/// A lead row of the manager and MD lists.
class TeamLead {
  const TeamLead({
    required this.id,
    required this.name,
    required this.status,
    this.company,
    this.ownerId,
    this.owner,
    this.team,
  });

  final int id;
  final String name;
  final String status;
  final String? company;
  final int? ownerId;
  final String? owner;
  final String? team;

  /// A row of `GET /api/manager/leads`, which names the owner `assigned_to`.
  factory TeamLead.fromManager(Map<String, dynamic> json) => TeamLead(
    id: json['id'] as int,
    name: json['name'] as String,
    status: normalizeLeadStatus(json['status']),
    company: json['company'] as String?,
    ownerId: json['assigned_to_id'] as int?,
    owner: json['assigned_to'] as String,
  );

  /// A row of `GET /api/leads`, which is the one that can search.
  factory TeamLead.fromLeads(Map<String, dynamic> json) {
    final lead = Lead.fromJson(json);
    return TeamLead(
      id: lead.id,
      name: lead.name,
      status: lead.status,
      company: lead.company,
      ownerId: lead.assignedToId,
      owner: lead.assignedToName,
      team: lead.teamName,
    );
  }
}
