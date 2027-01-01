import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> adminMenu(AppRole role) => const [
  AppMenuItem('/team', 'Team', Icons.groups_2_outlined),
  AppMenuItem('/team-leads', 'Leads by member', Icons.person_search_outlined),
  AppMenuItem('/reports', 'Team reports', Icons.pie_chart_outline),
  AppMenuItem('/revenue', 'Revenue', Icons.payments_outlined),
  AppMenuItem('/teams', 'Teams', Icons.groups_outlined),
  AppMenuItem('/employee-lookup', 'Employee Lookup', Icons.badge_outlined),
  AppMenuItem('/md-invoices', 'Invoices', Icons.receipt_long_outlined),
  AppMenuItem(
    '/md-points',
    'Points / Incentives',
    Icons.workspace_premium_outlined,
  ),
  AppMenuItem('/md-reports', 'Monthly performance', Icons.pie_chart_outline),
  AppMenuItem('/sales-approvals', 'Approvals', Icons.fact_check_outlined),
  AppMenuItem('/admin-users', 'User Management', Icons.people_outline),
  AppMenuItem('/admin-teams', 'Team Management', Icons.groups_outlined),
  AppMenuItem('/admin-approvals', 'Approvals', Icons.how_to_reg_outlined),
  AppMenuItem('/admin-hierarchy', 'Hierarchy', Icons.account_tree_outlined),
  AppMenuItem('/admin-audit-log', 'Audit Logs', Icons.history_outlined),
  AppMenuItem(
    '/admin-settings',
    'Company settings',
    Icons.settings_applications_outlined,
  ),
  AppMenuItem(
    '/platform-pending',
    'Pending signups',
    Icons.pending_actions_outlined,
  ),
  AppMenuItem('/platform-companies', 'All companies', Icons.business_outlined),
  AppMenuItem('/platform-logs', 'Audit Logs', Icons.list_alt_outlined),
  AppMenuItem('/platform-plans', 'Plans', Icons.workspace_premium_outlined),
  AppMenuItem(
    '/platform-session',
    'Platform session',
    Icons.verified_user_outlined,
  ),
  AppMenuItem('/profile', 'Profile', Icons.person_outline),
  AppMenuItem('/settings', 'Settings', Icons.settings_outlined),
];
