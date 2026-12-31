import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> salesMenu(AppRole role) => [
  if (role == AppRole.sales)
    const AppMenuItem('/dashboard', 'Dashboard', Icons.dashboard_outlined),
  const AppMenuItem('/leads', 'Leads', Icons.people_outline),
  const AppMenuItem(
    '/leads/unassigned',
    'Unassigned Pool',
    Icons.group_add_outlined,
  ),
  const AppMenuItem('/clients', 'Clients', Icons.business_outlined),
  const AppMenuItem('/tasks', 'Tasks', Icons.check_circle_outline),
  const AppMenuItem('/follow-ups', 'Follow-ups', Icons.calendar_today_outlined),
  const AppMenuItem('/performance', 'Performance', Icons.bar_chart_outlined),
  const AppMenuItem('/sales-reports', 'Reports', Icons.pie_chart_outline),
];
