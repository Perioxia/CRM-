import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/presentation/two_factor_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_approvals_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_audit_log_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_dashboard_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_hierarchy_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_team_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_teams_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_user_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_users_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_companies_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_company_detail_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_dashboard_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_logs_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_pending_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_plans_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_session_screen.dart';
import 'package:perioxia_crm/features/leaves/presentation/leave_settings_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_dashboard_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_leads_list_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_reports_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_member_detail_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_clients_list_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_dashboard_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_detail_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_lookup_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_invoices_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_performance_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_points_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_reports_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_revenue_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_teams_screen.dart';
import 'package:perioxia_crm/features/profile/presentation/profile_screen.dart';

import 'harness.dart';

class ScreenCase {
  const ScreenCase(
    this.name,
    this.screen, {
    required this.role,
    required this.responses,
    required this.shows,
    this.empty,
    this.emptyText,
  });

  final String name;
  final Widget screen;
  final AppRole role;

  /// Path to fixture name. The first is the screen's main load.
  final Map<String, String> responses;
  final String shows;

  /// Replaces responses to make the screen empty.
  final Map<String, Object?>? empty;
  final String? emptyText;
}

const _none = <Object?>[];
Map<String, Object?> _page(String key) => {key: _none, 'total': 0};

final screens = <ScreenCase>[
  const ScreenCase(
    'admin dashboard',
    AdminDashboardScreen(),
    role: AppRole.admin,
    responses: {'/api/admin/dashboard/stats': 'admin_dashboard'},
    shows: 'Total Staff',
  ),
  ScreenCase(
    'admin users',
    const AdminUsersScreen(),
    role: AppRole.admin,
    responses: const {'/api/admin/users': 'admin_users'},
    shows: 'QA Admin',
    empty: {'/api/admin/users': _page('users')},
    emptyText: 'No users found',
  ),
  const ScreenCase(
    'admin user detail',
    AdminUserDetailScreen(userId: 3),
    role: AppRole.admin,
    responses: {
      '/api/admin/users/3': 'admin_user',
      '/api/admin/teams': 'admin_teams',
    },
    shows: 'qa-sales@manualtest.local',
  ),
  ScreenCase(
    'admin teams',
    const AdminTeamsScreen(),
    role: AppRole.admin,
    responses: const {'/api/admin/teams': 'admin_teams'},
    shows: 'QA Alpha',
    empty: {'/api/admin/teams': _page('teams')},
    emptyText: 'No teams yet',
  ),
  const ScreenCase(
    'admin team detail',
    AdminTeamDetailScreen(teamId: 1),
    role: AppRole.admin,
    responses: {'/api/admin/teams/1': 'admin_team'},
    shows: 'Manager: QA Manager',
  ),
  ScreenCase(
    'admin approvals',
    const AdminApprovalsScreen(),
    role: AppRole.admin,
    responses: const {
      '/api/admin/approvals': 'admin_approvals',
      '/api/admin/transfer-requests': 'admin_transfers',
    },
    shows: 'Temp Pending',
    empty: {'/api/admin/approvals': _page('approvals')},
    emptyText: 'No pending signups',
  ),
  const ScreenCase(
    'hierarchy',
    AdminHierarchyScreen(),
    role: AppRole.admin,
    responses: {'/api/admin/hierarchy': 'admin_hierarchy'},
    shows: 'QA Alpha',
    empty: {
      '/api/admin/hierarchy': {'teams': _none},
    },
    emptyText: 'No teams yet',
  ),
  ScreenCase(
    'audit log',
    const AdminAuditLogScreen(),
    role: AppRole.admin,
    responses: const {'/api/admin/audit-log': 'admin_audit'},
    shows: 'call: outbound',
    empty: {'/api/admin/audit-log': _page('logs')},
    emptyText: 'No entries in this period',
  ),
  const ScreenCase(
    'company settings',
    AdminSettingsScreen(),
    role: AppRole.admin,
    responses: {'/api/admin/settings': 'admin_settings'},
    shows: 'Company Name',
  ),
  const ScreenCase(
    'platform dashboard',
    CrmPlatformDashboardScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/metrics/dashboard': 'platform_metrics'},
    shows: 'Companies',
  ),
  const ScreenCase(
    'platform pending',
    CrmPlatformPendingScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/companies/pending': 'platform_pending'},
    shows: 'Temp noco Co',
    empty: {
      '/api/platform/companies/pending': {'companies': _none},
    },
    emptyText: 'No pending companies',
  ),
  const ScreenCase(
    'platform companies',
    CrmPlatformCompaniesScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/companies': 'platform_companies'},
    shows: 'Manual QA Co',
    empty: {
      '/api/platform/companies': {'companies': _none},
    },
    emptyText: 'No companies found',
  ),
  const ScreenCase(
    'platform company',
    CrmPlatformCompanyDetailScreen(companyId: 2),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/companies/2': 'platform_company'},
    shows: 'Manual QA Co',
  ),
  const ScreenCase(
    'platform logs',
    CrmPlatformLogsScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/logs': 'platform_logs'},
    shows: 'Company rejected: no reason',
    empty: {
      '/api/platform/logs': {'logs': _none, 'total': 0},
    },
    emptyText: 'No entries in this period',
  ),
  const ScreenCase(
    'platform plans',
    CrmPlatformPlansScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/plans': 'platform_plans'},
    shows: 'Starter',
    empty: {
      '/api/platform/plans': {'plans': _none},
    },
    emptyText: 'No plans set up',
  ),
  const ScreenCase(
    'platform session',
    CrmPlatformSessionScreen(),
    role: AppRole.platformAdmin,
    responses: {'/api/platform/auth/me': 'platform_me'},
    shows: 'QA Platform Admin',
  ),
  const ScreenCase(
    'manager dashboard',
    ManagerDashboardScreen(),
    role: AppRole.manager,
    responses: {
      '/api/manager/dashboard': 'manager_dashboard',
      '/api/leads/dashboard': 'leads_dashboard',
    },
    shows: 'Team leads',
  ),
  const ScreenCase(
    'team',
    TeamScreen(),
    role: AppRole.manager,
    responses: {
      '/api/manager/team': 'manager_team',
      '/api/manager/monitoring': 'manager_monitoring',
      '/api/teams/mine': 'teams_mine',
    },
    shows: 'QA Sales',
    empty: {
      '/api/manager/team': {'team': _none},
    },
    emptyText: 'No sales executives in this team',
  ),
  const ScreenCase(
    'team member',
    TeamMemberDetailScreen(userId: 3),
    role: AppRole.manager,
    responses: {'/api/manager/team/3/performance': 'manager_member'},
    shows: 'QA Sales',
  ),
  const ScreenCase(
    'team reports',
    ManagerReportsScreen(),
    role: AppRole.manager,
    responses: {
      '/api/leads/dashboard': 'leads_dashboard',
      '/api/manager/reports/performance': 'manager_report',
    },
    shows: 'Outstanding',
  ),
  ScreenCase(
    'manager leads',
    const ManagerLeadsListScreen(),
    role: AppRole.manager,
    responses: const {
      '/api/manager/leads': 'manager_leads',
      '/api/manager/team': 'manager_team',
    },
    shows: 'Arjun Logistics 45',
    empty: {'/api/manager/leads': _page('leads')},
    emptyText: 'No leads',
  ),
  const ScreenCase(
    'MD dashboard',
    MdDashboardScreen(),
    role: AppRole.md,
    responses: {'/api/md/dashboard': 'md_dashboard'},
    shows: 'Total Revenue',
  ),
  const ScreenCase(
    'MD revenue',
    MdRevenueScreen(),
    role: AppRole.md,
    responses: {'/api/md/revenue': 'md_revenue'},
    shows: '30D Growth',
  ),
  const ScreenCase(
    'MD teams',
    MdTeamsScreen(),
    role: AppRole.md,
    responses: {'/api/md/teams': 'md_teams'},
    shows: 'Company performance',
    empty: {
      '/api/md/teams': {'teams': _none},
    },
    emptyText: 'No teams yet',
  ),
  ScreenCase(
    'employee lookup',
    const MdEmployeeLookupScreen(),
    role: AppRole.md,
    responses: const {'/api/md/employee-lookup': 'md_employees'},
    shows: 'QA Admin',
    empty: {'/api/md/employee-lookup': _page('employees')},
    emptyText: 'No users found',
  ),
  const ScreenCase(
    'employee detail',
    MdEmployeeDetailScreen(userId: 3),
    role: AppRole.md,
    responses: {'/api/md/employee-lookup/3': 'md_employee'},
    shows: 'BGP003',
  ),
  ScreenCase(
    'MD invoices',
    const MdInvoicesScreen(),
    role: AppRole.md,
    responses: const {'/api/md/invoices': 'md_invoices'},
    shows: 'DRAFT-68DE7495',
    empty: {'/api/md/invoices': _page('invoices')},
    emptyText: 'No invoices',
  ),
  const ScreenCase(
    'points',
    MdPointsScreen(),
    role: AppRole.md,
    responses: {'/api/md/points': 'md_points'},
    shows: 'Bonus pool',
    empty: {
      '/api/md/points': {
        'performance': _none,
        'total': 0,
        'summary': {
          'totalPoints': 0,
          'totalBonus': 0,
          'topPerformer': 'N/A',
          'topTier': 'N/A',
          'topPoints': 0,
          'tierCount': 0,
        },
      },
    },
    emptyText: 'Nobody earns points yet',
  ),
  const ScreenCase(
    'monthly performance',
    MdReportsScreen(),
    role: AppRole.md,
    responses: {'/api/md/performance/monthly': 'md_monthly'},
    shows: '1. QA Sales',
    empty: {
      '/api/md/performance/monthly': {'leaderboard': _none},
    },
    emptyText: 'No sales performance for this month.',
  ),
  const ScreenCase(
    'MD performance',
    MdPerformanceScreen(),
    role: AppRole.md,
    responses: {
      '/api/md/sales': 'md_sales',
      '/api/md/monitoring': 'md_monitoring',
    },
    shows: 'Total leads',
  ),
  ScreenCase(
    'MD clients',
    const MdClientsListScreen(),
    role: AppRole.md,
    responses: const {'/api/clients': 'clients'},
    shows: 'Neel Motors',
    empty: {'/api/clients': _page('items')},
    emptyText: 'No clients found',
  ),
  ScreenCase(
    'leaves',
    const LeaveSettingsScreen(),
    role: AppRole.manager,
    responses: const {'/api/leaves': 'leaves'},
    shows: 'QA Sales',
    empty: {'/api/leaves': _page('items')},
    emptyText: 'No leave requests yet',
  ),
  const ScreenCase(
    'two-factor',
    TwoFactorSettingsScreen(),
    role: AppRole.sales,
    responses: {'/api/auth/2fa/status': 'two_factor'},
    shows: '2FA is off.',
  ),
];

AdminServer _server(Map<String, String> responses) => AdminServer({
  for (final entry in responses.entries) entry.key: fixture(entry.value),
});

void main() {
  for (final case_ in screens) {
    group(case_.name, () {
      testWidgets('loading then data', (tester) async {
        final server = _server(case_.responses)..gate = Completer<void>();
        await pumpScreen(
          tester,
          case_.screen,
          server,
          role: case_.role,
          settle: false,
        );
        expect(
          find.byWidgetPredicate((w) => w is ProgressIndicator),
          findsWidgets,
        );
        server.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.textContaining(case_.shows), findsWidgets);
      });

      testWidgets('shows the server error with a retry', (tester) async {
        final path = case_.responses.keys.first;
        final server = _server(case_.responses)
          ..failures[path] = (403, 'Not allowed for you');
        await pumpScreen(tester, case_.screen, server, role: case_.role);
        expect(find.text('Not allowed for you'), findsOneWidget);
        server.failures.clear();
        await tapVisible(tester, find.text('Retry'));
        expect(find.textContaining(case_.shows), findsWidgets);
      });

      testWidgets('fits in Hindi on a dark theme', (tester) async {
        await pumpScreen(
          tester,
          case_.screen,
          _server(case_.responses),
          role: case_.role,
          locale: const Locale('hi'),
          theme: AppTheme.dark,
        );
        expect(tester.takeException(), isNull);
      });

      if (case_.empty != null) {
        testWidgets('empty', (tester) async {
          final server = _server(case_.responses)..routes.addAll(case_.empty!);
          await pumpScreen(tester, case_.screen, server, role: case_.role);
          expect(find.text(case_.emptyText!), findsOneWidget);
        });
      }
    });
  }

  testWidgets('profile shows the signed-in user', (tester) async {
    await pumpScreen(
      tester,
      const ProfileScreen(),
      AdminServer(),
      role: AppRole.manager,
    );
    expect(find.text('qa@manualtest.local'), findsOneWidget);
    expect(find.text('Manager'), findsOneWidget);
  });

  testWidgets('platform dashboard shows status bar, plan meters, and links', (
    tester,
  ) async {
    final server = _server({
      '/api/platform/metrics/dashboard': 'platform_metrics',
    });
    await pumpScreen(
      tester,
      const CrmPlatformDashboardScreen(),
      server,
      role: AppRole.platformAdmin,
    );
    expect(find.textContaining('Updated '), findsOneWidget);
    expect(find.byTooltip('Refresh'), findsOneWidget);
    expect(find.text('Queue is clear'), findsOneWidget);
    expect(find.text('0% of companies'), findsOneWidget);
    expect(find.text('Company status'), findsOneWidget);
    await tapVisible(tester, find.text('Pending approvals'));
    expect(find.text('at /platform-pending'), findsOneWidget);
  });

  testWidgets('platform dashboard View plans link opens plans', (tester) async {
    await pumpScreen(
      tester,
      const CrmPlatformDashboardScreen(),
      _server({'/api/platform/metrics/dashboard': 'platform_metrics'}),
      role: AppRole.platformAdmin,
    );
    await tapVisible(tester, find.text('View plans'));
    expect(find.text('at /platform-plans'), findsOneWidget);
  });

  testWidgets('platform companies Pending chip queries status=pending', (
    tester,
  ) async {
    final server = _server({'/api/platform/companies': 'platform_companies'});
    await pumpScreen(
      tester,
      const CrmPlatformCompaniesScreen(),
      server,
      role: AppRole.platformAdmin,
    );
    await tapVisible(tester, find.widgetWithText(FilterChip, 'Pending'));
    expect(server.sent.last.query, contains('status=pending'));
  });

  testWidgets('admin dashboard keeps Recent activity when empty', (
    tester,
  ) async {
    final server = AdminServer({
      '/api/admin/dashboard/stats': {
        ...(fixture('admin_dashboard') as Map<String, dynamic>),
        'recent_activity': _none,
        'action_required': [
          {'title': 'Invite pending', 'link': '/admin/users'},
          {'title': 'Reassign team', 'link': '/admin/hierarchy'},
        ],
      },
    });
    await pumpScreen(tester, const AdminDashboardScreen(), server);
    expect(find.text('Invite pending'), findsOneWidget);
    expect(find.text('Reassign team'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('No recent activity'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Recent activity'), findsOneWidget);
    expect(find.text('View All'), findsOneWidget);
    expect(find.text('No recent activity'), findsOneWidget);
  });

  testWidgets('points shows empty search message, badges, initials, refresh', (
    tester,
  ) async {
    final server = _server({'/api/md/points': 'md_points'});
    await pumpScreen(
      tester,
      const MdPointsScreen(),
      server,
      role: AppRole.md,
    );
    expect(find.byTooltip('Refresh'), findsOneWidget);
    expect(find.text('QS'), findsOneWidget);
    expect(find.text('Platinum'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Silver'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Silver'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'nobody-matches-xyz');
    await tester.pumpAndSettle();
    expect(find.text('No matching performance records'), findsOneWidget);
  });

  testWidgets('revenue color-codes weekly delta pills', (tester) async {
    final revenue = Map<String, dynamic>.from(
      fixture('md_revenue') as Map<String, dynamic>,
    );
    revenue['summaryTable'] = [
      {'id': 1, 'period': 'W1', 'revenue': '₹100', 'delta': '+12%'},
      {'id': 2, 'period': 'W2', 'revenue': '₹80', 'delta': '-5%'},
      {'id': 3, 'period': 'W3', 'revenue': '₹80', 'delta': '0%'},
    ];
    await pumpScreen(
      tester,
      const MdRevenueScreen(),
      AdminServer({'/api/md/revenue': revenue}),
      role: AppRole.md,
    );
    await tester.scrollUntilVisible(
      find.text('0%'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('+12%'), findsOneWidget);
    expect(find.text('-5%'), findsOneWidget);
    expect(find.text('0%'), findsOneWidget);
  });

  testWidgets('employee detail shows supervisor and avg conversions/member', (
    tester,
  ) async {
    final detail = Map<String, dynamic>.from(
      fixture('md_employee') as Map<String, dynamic>,
    );
    detail['employee'] = {
      ...(detail['employee'] as Map<String, dynamic>),
      'reporting_to': 'QA Lead',
    };
    detail['team_performance'] = {
      ...(detail['team_performance'] as Map<String, dynamic>),
      'avg_converted_per_member': 2.5,
    };
    await pumpScreen(
      tester,
      const MdEmployeeDetailScreen(userId: 3),
      AdminServer({'/api/md/employee-lookup/3': detail}),
      role: AppRole.md,
    );
    expect(find.text('Supervisor'), findsOneWidget);
    expect(find.text('QA Lead'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Avg Conversions/Member'),
      200,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .first,
    );
    expect(find.text('Avg Conversions/Member'), findsOneWidget);
    expect(find.text('2.5'), findsOneWidget);
  });
}
