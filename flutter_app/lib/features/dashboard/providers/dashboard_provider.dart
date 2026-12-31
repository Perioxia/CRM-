import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';

typedef PriorityTask = ({int id, String title, String? dueDate, bool overdue});

typedef Slice = ({String label, int count});

/// `GET /api/leads/dashboard`.
class DashboardData {
  const DashboardData({
    required this.totalLeads,
    required this.closedLeads,
    required this.lostLeads,
    required this.activeLeads,
    required this.stalledLeads,
    required this.conversionRate,
    required this.totalRevenue,
    required this.paidRevenue,
    required this.outstandingRevenue,
    required this.myOrders,
    required this.myRevenue,
    required this.tasksCompleted,
    required this.tasksInProgress,
    required this.tasksOverdue,
    required this.newLeadsThisWeek,
    required this.tasksDoneThisWeek,
    required this.priorityTasks,
    required this.leadsByStatus,
    required this.leadsBySource,
  });

  final int totalLeads;
  final int closedLeads;
  final int lostLeads;
  final int activeLeads;
  final int stalledLeads;
  final int conversionRate;
  final num totalRevenue;
  final num paidRevenue;
  final num outstandingRevenue;
  final int myOrders;
  final num myRevenue;
  final int tasksCompleted;
  final int tasksInProgress;
  final int tasksOverdue;
  final int newLeadsThisWeek;
  final int tasksDoneThisWeek;
  final List<PriorityTask> priorityTasks;
  final List<Slice> leadsByStatus;
  final List<Slice> leadsBySource;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final metrics = jsonObject(json['metrics']);
    final tasks = jsonObject(json['task_metrics']);
    final activity = jsonObject(json['activity']);

    final byStatus = <String, int>{};
    for (final row in json['leadsByStatus'] as List) {
      final slice = jsonObject(row);
      final status = normalizeLeadStatus(slice['status']);
      byStatus[status] = (byStatus[status] ?? 0) + (slice['count'] as int);
    }

    return DashboardData(
      totalLeads: metrics['total_leads'] as int,
      closedLeads: metrics['closed_leads'] as int,
      lostLeads: metrics['lost_leads'] as int,
      activeLeads: metrics['active_leads'] as int,
      stalledLeads: metrics['stalled_leads'] as int,
      conversionRate: metrics['conversion_rate'] as int,
      totalRevenue: metrics['total_revenue'] as num,
      paidRevenue: metrics['paid_revenue'] as num,
      outstandingRevenue: metrics['outstanding_revenue'] as num,
      myOrders: metrics['my_orders'] as int,
      myRevenue: metrics['my_revenue'] as num,
      tasksCompleted: tasks['completed'] as int,
      tasksInProgress: tasks['in_progress'] as int,
      tasksOverdue: tasks['overdue'] as int,
      newLeadsThisWeek: activity['new_leads_this_week'] as int,
      tasksDoneThisWeek: activity['tasks_done_this_week'] as int,
      priorityTasks: jsonRows(
        json['priority_tasks'],
        (row) => (
          id: row['id'] as int,
          title: row['title'] as String,
          dueDate: row['dueDate'] as String?,
          overdue: row['statusReason'] == 'OVERDUE',
        ),
      ),
      leadsByStatus: [
        for (final entry in byStatus.entries)
          (label: entry.key, count: entry.value),
      ]..sort((a, b) => b.count - a.count),
      leadsBySource: jsonRows(
        json['leadsBySource'],
        (row) => (label: row['source'] as String, count: row['count'] as int),
      )..sort((a, b) => b.count - a.count),
    );
  }
}

/// The argument is the server's `period`: week, month, year, or null for all time.
final dashboardProvider = FutureProvider.autoDispose
    .family<DashboardData, String?>((ref, period) async {
      final response = await ref
          .watch(apiClientProvider)
          .get(
            ApiEndpoints.leadsDashboard,
            queryParameters: {'period': ?period},
          );
      return DashboardData.fromJson(jsonObject(response.data));
    });
