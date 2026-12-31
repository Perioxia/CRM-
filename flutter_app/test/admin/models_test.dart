import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:perioxia_crm/data/repositories/auth_repository.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';
import 'package:perioxia_crm/data/repositories/crm_platform_repository.dart';
import 'package:perioxia_crm/data/repositories/leave_repository.dart';
import 'package:perioxia_crm/data/repositories/manager_repository.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';

import 'harness.dart';

typedef Load = Future<List<Object?>> Function(ProviderContainer container);

/// One list the app reads: the call that reads it, the responses it is built
/// from, and where in them the list is.
class ListCase {
  const ListCase(
    this.name,
    this.load, {
    required this.responses,
    required this.listAt,
    required this.first,
    required this.expected,
  });

  final String name;
  final Load load;

  /// Path to fixture name.
  final Map<String, String> responses;

  /// The fixture and the keys leading to the list inside it.
  final (String, List<String>) listAt;

  /// Reads one value of the first parsed row.
  final Object? Function(dynamic row) first;
  final Object? expected;
}

T _read<T>(ProviderContainer c, Provider<T> provider) => c.read(provider);

CompanyAdminRepository _admin(ProviderContainer c) =>
    _read(c, companyAdminRepositoryProvider);
CrmPlatformRepository _platform(ProviderContainer c) =>
    _read(c, crmPlatformRepositoryProvider);
ManagerRepository _manager(ProviderContainer c) =>
    _read(c, managerRepositoryProvider);
MdRepository _md(ProviderContainer c) => _read(c, mdRepositoryProvider);

const _dashboard = {'/api/admin/dashboard/stats': 'admin_dashboard'};
const _managerDashboard = {
  '/api/manager/dashboard': 'manager_dashboard',
  '/api/leads/dashboard': 'leads_dashboard',
};
const _team = {
  '/api/manager/team': 'manager_team',
  '/api/manager/monitoring': 'manager_monitoring',
};
const _mdDashboard = {'/api/md/dashboard': 'md_dashboard'};
const _mdRevenue = {'/api/md/revenue': 'md_revenue'};
const _mdSales = {'/api/md/sales': 'md_sales'};
const _mdMonitoring = {'/api/md/monitoring': 'md_monitoring'};

final cases = <ListCase>[
  ListCase(
    'admin dashboard stats',
    (c) async => (await _admin(c).dashboard()).stats,
    responses: _dashboard,
    listAt: ('admin_dashboard', ['stats']),
    first: (s) => '${s.label}=${s.value}',
    expected: 'Total Staff=5',
  ),
  ListCase(
    'admin recent activity',
    (c) async => (await _admin(c).dashboard()).activity,
    responses: _dashboard,
    listAt: ('admin_dashboard', ['recent_activity']),
    first: (a) => a.entity,
    expected: 'call',
  ),
  ListCase(
    'admin users',
    (c) async => (await _admin(c).users(skip: 0, limit: 30)).items,
    responses: {'/api/admin/users': 'admin_users'},
    listAt: ('admin_users', ['users']),
    first: (u) => '${u.id} ${u.code} ${u.role} ${u.status} ${u.team}',
    expected: '1 BGP001 admin active QA Alpha',
  ),
  ListCase(
    'admin teams',
    (c) async => (await _admin(c).teams(skip: 0, limit: 30)).items,
    responses: {'/api/admin/teams': 'admin_teams'},
    listAt: ('admin_teams', ['teams']),
    first: (t) => '${t.name} ${t.memberCount} ${t.managerName}',
    expected: 'QA Alpha 5 QA Manager',
  ),
  ListCase(
    'admin team members',
    (c) async => (await _admin(c).team(1)).members,
    responses: {'/api/admin/teams/1': 'admin_team'},
    listAt: ('admin_team', ['members']),
    first: (m) => '${m.name} ${m.role}',
    expected: 'QA Admin admin',
  ),
  ListCase(
    'hierarchy teams',
    (c) => _admin(c).hierarchy(),
    responses: {'/api/admin/hierarchy': 'admin_hierarchy'},
    listAt: ('admin_hierarchy', ['teams']),
    first: (t) => '${t.name} ${t.managerName} ${t.members.length}',
    expected: 'QA Alpha QA Manager 2',
  ),
  ListCase(
    'pending signups',
    (c) async => (await _admin(c).approvals(skip: 0, limit: 30)).items,
    responses: {'/api/admin/approvals': 'admin_approvals'},
    listAt: ('admin_approvals', ['approvals']),
    first: (a) => '${a.name} ${a.role}',
    expected: 'Temp Pending sales',
  ),
  ListCase(
    'transfer requests',
    (c) => _admin(c).pendingTransfers(),
    responses: {'/api/admin/transfer-requests': 'admin_transfers'},
    listAt: ('admin_transfers', ['requests']),
    first: (r) => '${r.userName}: ${r.currentTeam} > ${r.targetTeam}',
    expected: 'Temp mgr: Temp admin area > Temp renamed',
  ),
  ListCase(
    'invites',
    (c) async => (await _admin(c).invites(skip: 0, limit: 30)).items,
    responses: {'/api/admin/invites': 'admin_invites'},
    listAt: ('admin_invites', ['invites']),
    first: (i) => '${i.name} ${i.role} ${i.status}',
    expected: 'Temp md md accepted',
  ),
  ListCase(
    'audit log',
    (c) async => (await _admin(c).auditLog(skip: 0, limit: 30, days: 7)).items,
    responses: {'/api/admin/audit-log': 'admin_audit'},
    listAt: ('admin_audit', ['logs']),
    first: (e) => '${e.admin} ${e.action} ${e.entity}',
    expected: 'QA Sales created call: outbound',
  ),
  ListCase(
    'lead stages',
    (c) async => (await _admin(c).settings()).leadStages,
    responses: {'/api/admin/settings': 'admin_settings'},
    listAt: ('admin_settings', ['lead_stages']),
    first: (s) => s,
    expected: 'New',
  ),
  ListCase(
    'lost reasons',
    (c) async => (await _admin(c).settings()).lostReasons,
    responses: {'/api/admin/settings': 'admin_settings'},
    listAt: ('admin_settings', ['lost_reasons']),
    first: (s) => s,
    expected: 'No budget',
  ),
  ListCase(
    'manager dashboard members',
    (c) async => (await _manager(c).dashboard()).members,
    responses: _managerDashboard,
    listAt: ('manager_dashboard', ['team_members']),
    first: (m) => '${m.name} ${m.active}',
    expected: 'QA Sales 30',
  ),
  ListCase(
    'manager overdue tasks',
    (c) async => (await _manager(c).dashboard()).overdueTasks,
    responses: _managerDashboard,
    listAt: ('manager_dashboard', ['priority_tasks']),
    first: (t) => t.title,
    expected: 'Send proposal 1',
  ),
  ListCase(
    'team roster',
    (c) async => (await _manager(c).teamOverview()).members,
    responses: _team,
    listAt: ('manager_team', ['team']),
    first: (m) => '${m.name} ${m.leadCount} ${m.presence}',
    expected: 'QA Sales 30 online',
  ),
  ListCase(
    'team monitoring',
    (c) async => (await _manager(c).teamOverview()).members,
    responses: _team,
    listAt: ('manager_monitoring', ['team_members']),
    first: (m) => m.pendingTasks,
    expected: 37,
  ),
  ListCase(
    'roster for pickers',
    (c) => _manager(c).roster(),
    responses: {'/api/manager/team': 'manager_team'},
    listAt: ('manager_team', ['team']),
    first: (m) => m.name,
    expected: 'QA Sales',
  ),
  ListCase(
    'manager report members',
    (c) async => (await _manager(c).report()).members,
    responses: {'/api/manager/reports/performance': 'manager_report'},
    listAt: ('manager_report', ['member_breakdown']),
    first: (m) => '${m.name} ${m.leads}',
    expected: 'QA Sales 30',
  ),
  ListCase(
    'manager leads',
    (c) async => (await _manager(c).leads(skip: 0, limit: 30)).items,
    responses: {'/api/manager/leads': 'manager_leads'},
    listAt: ('manager_leads', ['leads']),
    first: (l) => '${l.name} ${l.status} ${l.owner} ${l.ownerId}',
    expected: 'Arjun Logistics 45 Active QA Sales 3',
  ),
  ListCase(
    'manager lead search',
    (c) async =>
        (await _manager(c).leads(skip: 0, limit: 30, search: 'a')).items,
    responses: {'/api/leads': 'leads'},
    listAt: ('leads', ['items']),
    first: (l) => l.owner,
    expected: 'QA Sales',
  ),
  ListCase(
    'team invoices',
    (c) async =>
        (await _manager(c).getTeamInvoices())['items'] as List<Object?>,
    responses: {'/api/manager/invoices': 'manager_invoices'},
    listAt: ('manager_invoices', ['items']),
    first: (i) => i['client'],
    expected: 'Sahyadri Clinic',
  ),
  ListCase(
    'transfer targets',
    (c) => _manager(c).companyTeams(),
    responses: {'/api/manager/teams': 'manager_teams'},
    listAt: ('manager_teams', ['teams']),
    first: (t) => t.name,
    expected: 'QA Alpha',
  ),
  ListCase(
    'MD KPIs',
    (c) async => (await _md(c).dashboard()).kpis,
    responses: _mdDashboard,
    listAt: ('md_dashboard', ['kpis']),
    first: (k) => k.label,
    expected: 'Total Revenue',
  ),
  ListCase(
    'MD pipeline stages',
    (c) async => (await _md(c).dashboard()).stages,
    responses: _mdDashboard,
    listAt: ('md_dashboard', ['pipelineSummary', 'stageDistribution']),
    first: (s) => '${s.stage} ${s.count}',
    expected: 'New 45',
  ),
  ListCase(
    'MD invoice health',
    (c) async => (await _md(c).dashboard()).invoiceHealth,
    responses: _mdDashboard,
    listAt: ('md_dashboard', ['financeSnapshot', 'invoiceHealth']),
    first: (h) => h.name,
    expected: 'Paid',
  ),
  ListCase(
    'MD brief',
    (c) async => (await _md(c).dashboard()).brief,
    responses: _mdDashboard,
    listAt: ('md_dashboard', ['aiBrief']),
    first: (b) => b.title,
    expected: 'All Clear',
  ),
  ListCase(
    'MD trends',
    (c) async => (await _md(c).dashboard()).trends,
    responses: _mdDashboard,
    listAt: ('md_dashboard', ['trendWatchlist']),
    first: (t) => t.delta,
    expected: '+4500%',
  ),
  ListCase(
    'revenue KPIs',
    (c) async => (await _md(c).revenue()).kpis,
    responses: _mdRevenue,
    listAt: ('md_revenue', ['kpis']),
    first: (k) => k.change,
    expected: '+0%',
  ),
  ListCase(
    'revenue weeks',
    (c) async => (await _md(c).revenue()).weeks,
    responses: _mdRevenue,
    listAt: ('md_revenue', ['summaryTable']),
    first: (w) => w.period,
    expected: 'Dec 03 - Dec 10',
  ),
  ListCase(
    'revenue risks',
    (c) async => (await _md(c).revenue()).risks,
    responses: _mdRevenue,
    listAt: ('md_revenue', ['risks']),
    first: (r) => r.severity,
    expected: 'High',
  ),
  ListCase(
    'MD teams',
    (c) => _md(c).teams(),
    responses: {'/api/md/teams': 'md_teams'},
    listAt: ('md_teams', ['teams']),
    first: (t) => '${t.name} ${t.manager} ${t.leads} ${t.members.length}',
    expected: 'QA Alpha QA Manager 30 2',
  ),
  ListCase(
    'employees',
    (c) async => (await _md(c).employees(skip: 0, limit: 30)).items,
    responses: {'/api/md/employee-lookup': 'md_employees'},
    listAt: ('md_employees', ['employees']),
    first: (e) => '${e.id} ${e.code} ${e.role}',
    expected: '1 BGP001 admin',
  ),
  ListCase(
    'MD invoices',
    (c) async => (await _md(c).invoices(skip: 0, limit: 30)).items,
    responses: {'/api/md/invoices': 'md_invoices'},
    listAt: ('md_invoices', ['invoices']),
    first: (i) => '${i.id} ${i.number} ${i.amount}',
    expected: '5 DRAFT-68DE7495 ₹8,844.10',
  ),
  ListCase(
    'MD clients',
    (c) async => (await _md(c).clients(skip: 0, limit: 30)).items,
    responses: {'/api/clients': 'clients'},
    listAt: ('clients', ['items']),
    first: (x) => x.name,
    expected: 'Neel Motors',
  ),
  ListCase(
    'points',
    (c) async => (await _md(c).points('30d')).people,
    responses: {'/api/md/points': 'md_points'},
    listAt: ('md_points', ['performance']),
    first: (p) => '${p.code} ${p.points} ${p.bonus}',
    expected: 'BGP003 1500 7500',
  ),
  ListCase(
    'monthly leaderboard',
    (c) => _md(c).monthlyPerformance(DateTime(2026, 12)),
    responses: {'/api/md/performance/monthly': 'md_monthly'},
    listAt: ('md_monthly', ['leaderboard']),
    first: (p) => '${p.name} ${p.leads}',
    expected: 'QA Sales 30',
  ),
  ListCase(
    'sales teams',
    (c) async => (await _md(c).sales()).teams,
    responses: _mdSales,
    listAt: ('md_sales', ['team_performance']),
    first: (t) => '${t.team} ${t.leads}',
    expected: 'QA Alpha 45',
  ),
  ListCase(
    'sales insights',
    (c) async => (await _md(c).sales()).insights,
    responses: _mdSales,
    listAt: ('md_sales', ['aiInsights']),
    first: (i) => i.evidence,
    expected: 'Win rate at 0%',
  ),
  ListCase(
    'alerts',
    (c) async => (await _md(c).monitoring()).alerts,
    responses: _mdMonitoring,
    listAt: ('md_monitoring', ['alerts']),
    first: (a) => a.severity,
    expected: 'High',
  ),
  ListCase(
    'team status',
    (c) async => (await _md(c).monitoring()).teams,
    responses: _mdMonitoring,
    listAt: ('md_monitoring', ['team_status']),
    first: (t) => '${t.team} ${t.leads}',
    expected: 'QA Alpha 45',
  ),
  ListCase(
    'monitoring notes',
    (c) async => (await _md(c).monitoring()).notes,
    responses: _mdMonitoring,
    listAt: ('md_monitoring', ['ai_interpretation']),
    first: (n) => n.title,
    expected: 'SLA Degradation',
  ),
  ListCase(
    'plan distribution',
    (c) async => (await _platform(c).metrics()).plans,
    responses: {'/api/platform/metrics/dashboard': 'platform_metrics'},
    listAt: ('platform_metrics', ['plan_distribution']),
    first: (p) => '${p.planId} ${p.count}',
    expected: '1 1',
  ),
  ListCase(
    'companies',
    (c) => _platform(c).companies(),
    responses: {'/api/platform/companies': 'platform_companies'},
    listAt: ('platform_companies', ['companies']),
    first: (x) => '${x.name} ${x.status} ${x.userCount}',
    expected: 'Manual QA Co trial 5',
  ),
  ListCase(
    'pending companies',
    (c) => _platform(c).pendingCompanies(),
    responses: {'/api/platform/companies/pending': 'platform_pending'},
    listAt: ('platform_pending', ['companies']),
    first: (x) => '${x.name} ${x.status}',
    expected: 'Temp noco Co pending',
  ),
  ListCase(
    'plans',
    (c) => _platform(c).plans(),
    responses: {'/api/platform/plans': 'platform_plans'},
    listAt: ('platform_plans', ['plans']),
    first: (p) => '${p.name} ${p.currency} ${p.maxUsers}',
    expected: 'Starter INR 10',
  ),
  ListCase(
    'platform logs',
    (c) async => (await _platform(c).logs(30)).logs,
    responses: {'/api/platform/logs': 'platform_logs'},
    listAt: ('platform_logs', ['logs']),
    first: (l) => l.performedBy,
    expected: 'QA Platform Admin',
  ),
  ListCase(
    'recovery codes',
    (c) => c.read(authRepositoryProvider).twoFactorConfirm(code: '123456'),
    responses: {'/api/auth/2fa/confirm': 'two_factor_confirm'},
    listAt: ('two_factor_confirm', ['recovery_codes']),
    first: (code) => code,
    expected: 'AAAA-1111',
  ),
  ListCase(
    'leave requests',
    (c) async =>
        (await c.read(leaveRepositoryProvider).leaves(skip: 0, limit: 30))
            .items,
    responses: {'/api/leaves': 'leaves'},
    listAt: ('leaves', ['items']),
    first: (l) => '${l.userName} ${l.from} ${l.status}',
    expected: 'QA Sales 2027-01-10 Pending',
  ),
];

void main() {
  for (final test_ in cases) {
    test('${test_.name} parses the sample and refuses a lost key', () async {
      final server = AdminServer({
        for (final entry in test_.responses.entries)
          entry.key: fixture(entry.value),
      });
      server.replies.addAll(server.routes);
      final rows = await test_.load(adminContainer(server));
      expect(rows, isNotEmpty);
      expect(test_.first(rows.first), test_.expected);

      final (name, keys) = test_.listAt;
      final path = test_.responses.entries
          .firstWhere((entry) => entry.value == name)
          .key;
      final broken = fixture(name) as Map<String, dynamic>;
      var holder = broken;
      for (final key in keys.take(keys.length - 1)) {
        holder = holder[key] as Map<String, dynamic>;
      }
      expect(holder.remove(keys.last), isNotNull);
      server.routes[path] = broken;
      server.replies[path] = broken;
      await expectLater(test_.load(adminContainer(server)), throwsA(anything));
    });
  }
}
