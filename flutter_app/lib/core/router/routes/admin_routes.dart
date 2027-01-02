import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_names.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/approvals/presentation/sales_approvals_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/two_factor_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_approvals_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_audit_log_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_hierarchy_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_team_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_teams_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_user_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_users_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_companies_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_company_detail_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_logs_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_pending_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_plans_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_session_screen.dart';
import 'package:perioxia_crm/features/leaves/presentation/leave_settings_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_leads_list_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_reports_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_member_detail_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_detail_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_lookup_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_invoices_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_points_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_reports_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_revenue_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_teams_screen.dart';
import 'package:perioxia_crm/features/more/presentation/more_screen.dart';
import 'package:perioxia_crm/features/profile/presentation/profile_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/notification_preferences_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_screen.dart';

List<RouteBase> get adminRoutes => [
  GoRoute(
    path: '/more',
    name: RouteNames.more,
    builder: (_, _) => const MoreScreen(),
  ),
  GoRoute(
    path: '/profile',
    name: RouteNames.profile,
    builder: (_, _) => const ProfileScreen(),
  ),
  GoRoute(
    path: '/settings',
    name: RouteNames.settings,
    builder: (_, _) => const SettingsScreen(),
  ),
  GoRoute(
    path: '/settings/2fa',
    name: RouteNames.settings2fa,
    builder: (_, _) => const TwoFactorSettingsScreen(),
  ),
  GoRoute(
    path: '/settings/security',
    redirect: (_, _) => '/settings/2fa',
  ),
  GoRoute(
    path: '/settings/leave',
    name: RouteNames.leaveSettings,
    builder: (_, _) => const LeaveSettingsScreen(),
  ),
  GoRoute(
    path: '/settings/notification-preferences',
    name: RouteNames.notificationPreferences,
    builder: (_, _) => const NotificationPreferencesScreen(),
  ),
  GoRoute(
    path: '/team-leads',
    builder: (_, _) => const ManagerLeadsListScreen(),
  ),
  GoRoute(
    path: '/team',
    name: RouteNames.team,
    builder: (_, _) => const TeamScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.teamMember,
        builder: (_, state) =>
            withId(state, (id) => TeamMemberDetailScreen(userId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/reports',
    name: RouteNames.managerReports,
    builder: (_, _) => const ManagerReportsScreen(),
  ),
  GoRoute(
    path: '/revenue',
    name: RouteNames.revenue,
    builder: (_, _) => const MdRevenueScreen(),
  ),
  GoRoute(
    path: '/teams',
    name: RouteNames.mdTeams,
    builder: (_, _) => const MdTeamsScreen(),
  ),
  GoRoute(
    path: '/employee-lookup',
    name: RouteNames.employeeLookup,
    builder: (_, _) => const MdEmployeeLookupScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.employeeDetail,
        builder: (_, state) =>
            withId(state, (id) => MdEmployeeDetailScreen(userId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/md-invoices',
    name: RouteNames.mdInvoices,
    builder: (_, state) =>
        MdInvoicesScreen(initialSearch: state.uri.queryParameters['search']),
  ),
  GoRoute(
    path: '/md-points',
    name: RouteNames.mdPoints,
    builder: (_, _) => const MdPointsScreen(),
  ),
  GoRoute(
    path: '/md-reports',
    name: RouteNames.mdReports,
    builder: (_, _) => const MdReportsScreen(),
  ),
  GoRoute(
    path: '/admin-users',
    name: RouteNames.adminUsers,
    builder: (_, _) => const AdminUsersScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.adminUserDetail,
        builder: (_, state) =>
            withId(state, (id) => AdminUserDetailScreen(userId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/admin-teams',
    name: RouteNames.adminTeamsRoute,
    builder: (_, _) => const AdminTeamsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.adminTeamDetail,
        builder: (_, state) =>
            withId(state, (id) => AdminTeamDetailScreen(teamId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/admin-approvals',
    name: RouteNames.adminApprovalsRoute,
    builder: (_, state) =>
        AdminApprovalsScreen(tab: state.uri.queryParameters['tab']),
  ),
  GoRoute(
    path: '/sales-approvals',
    name: RouteNames.salesApprovals,
    builder: (_, state) =>
        SalesApprovalsScreen(tab: state.uri.queryParameters['tab']),
  ),
  GoRoute(
    path: '/admin-hierarchy',
    name: RouteNames.adminHierarchy,
    builder: (_, _) => const AdminHierarchyScreen(),
  ),
  GoRoute(
    path: '/admin-audit-log',
    name: RouteNames.adminAuditLog,
    builder: (_, _) => const AdminAuditLogScreen(),
  ),
  GoRoute(
    path: '/admin-settings',
    name: RouteNames.adminSettings,
    builder: (_, _) => const AdminSettingsScreen(),
  ),
  GoRoute(
    path: '/platform-companies',
    name: RouteNames.platformCompanies,
    builder: (_, _) => const CrmPlatformCompaniesScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.platformCompanyDetail,
        builder: (_, state) => withId(
          state,
          (id) => CrmPlatformCompanyDetailScreen(companyId: id),
        ),
      ),
    ],
  ),
  GoRoute(
    path: '/platform-pending',
    name: RouteNames.platformPending,
    builder: (_, _) => const CrmPlatformPendingScreen(),
  ),
  GoRoute(
    path: '/platform-requests',
    name: RouteNames.platformRequests,
    redirect: (_, _) => '/platform-pending',
  ),
  GoRoute(
    path: '/platform-logs',
    name: RouteNames.platformLogs,
    builder: (_, _) => const CrmPlatformLogsScreen(),
  ),
  GoRoute(
    path: '/platform-plans',
    name: RouteNames.platformPlans,
    builder: (_, _) => const CrmPlatformPlansScreen(),
  ),
  GoRoute(
    path: '/platform-session',
    name: RouteNames.platformSession,
    builder: (_, _) => const CrmPlatformSessionScreen(),
  ),
];
