import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_names.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/clients/presentation/client_detail_screen.dart';
import 'package:perioxia_crm/features/clients/presentation/clients_entry.dart';
import 'package:perioxia_crm/features/dashboard/presentation/dashboard_entry.dart';
import 'package:perioxia_crm/features/dashboard/presentation/sales_reports_screen.dart';
import 'package:perioxia_crm/features/follow_ups/presentation/follow_ups_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_trash_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/leads_list_screen.dart';
import 'package:perioxia_crm/features/leads/presentation/unassigned_pool_screen.dart';
import 'package:perioxia_crm/features/performance/presentation/performance_entry.dart';
import 'package:perioxia_crm/features/tasks/presentation/tasks_screen.dart';

List<RouteBase> get salesRoutes => [
  GoRoute(
    path: '/dashboard',
    name: RouteNames.dashboard,
    builder: (_, _) => const DashboardEntry(),
  ),
  // Before /leads, so that "unassigned" is not read as a lead id.
  GoRoute(
    path: '/leads/unassigned',
    builder: (_, _) => const UnassignedPoolScreen(),
  ),
  GoRoute(
    path: '/leads',
    name: RouteNames.leads,
    builder: (_, _) => const LeadsListScreen(),
    routes: [
      GoRoute(path: 'trash', builder: (_, _) => const LeadTrashScreen()),
      GoRoute(
        path: ':id',
        name: RouteNames.leadDetail,
        builder: (_, state) =>
            withId(state, (id) => LeadDetailScreen(leadId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/clients',
    name: RouteNames.clients,
    builder: (_, _) => const ClientsEntry(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.clientDetail,
        builder: (_, state) =>
            withId(state, (id) => ClientDetailScreen(clientId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/tasks',
    name: RouteNames.tasks,
    builder: (_, _) => const TasksScreen(),
  ),
  GoRoute(
    path: '/follow-ups',
    name: RouteNames.followUps,
    builder: (_, _) => const FollowUpsScreen(),
  ),
  GoRoute(
    path: '/performance',
    name: RouteNames.performance,
    builder: (_, state) =>
        PerformanceEntry(tab: state.uri.queryParameters['tab']),
  ),
  GoRoute(
    path: '/sales-reports',
    name: RouteNames.salesReports,
    builder: (_, _) => const SalesReportsScreen(),
  ),
];
