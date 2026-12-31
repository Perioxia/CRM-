import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/sales_home.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/notifications/providers/notifications_provider.dart';
import 'package:perioxia_crm/features/shell/shell_status.dart';
import 'package:perioxia_crm/features/team/team_providers.dart';
import 'package:perioxia_crm/features/team/team_switcher.dart';
import 'package:perioxia_crm/shared/widgets/live_refresh.dart';

typedef ShellTab = ({
  String path,
  String label,
  IconData icon,
  IconData selectedIcon,
});

const ShellTab _dashboard = (
  path: '/dashboard',
  label: 'Dashboard',
  icon: Icons.dashboard_outlined,
  selectedIcon: Icons.dashboard,
);
const ShellTab _leads = (
  path: '/leads',
  label: 'Leads',
  icon: Icons.people_outline,
  selectedIcon: Icons.people,
);
const ShellTab _more = (
  path: '/more',
  label: 'More',
  icon: Icons.more_horiz,
  selectedIcon: Icons.more_horiz,
);

/// Bottom navigation for [role]; every path must pass [canAccess].
List<ShellTab> shellTabs(AppRole? role) => switch (role) {
  AppRole.sales => const [
    _leads,
    (
      path: '/follow-ups',
      label: 'Follow-ups',
      icon: Icons.calendar_today_outlined,
      selectedIcon: Icons.calendar_today,
    ),
    (
      path: '/invoices',
      label: 'Invoices',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    _more,
  ],
  AppRole.manager => const [
    _dashboard,
    (
      path: '/team',
      label: 'Team',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
    ),
    _leads,
    (
      path: '/tasks',
      label: 'Tasks',
      icon: Icons.check_circle_outline,
      selectedIcon: Icons.check_circle,
    ),
    _more,
  ],
  AppRole.md => const [
    _dashboard,
    (
      path: '/revenue',
      label: 'Revenue',
      icon: Icons.payments_outlined,
      selectedIcon: Icons.payments,
    ),
    _leads,
    (
      path: '/teams',
      label: 'Teams',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
    ),
    _more,
  ],
  AppRole.admin => const [
    _dashboard,
    (
      path: '/admin-users',
      label: 'Staff',
      icon: Icons.people_outline,
      selectedIcon: Icons.people,
    ),
    (
      path: '/admin-teams',
      label: 'Teams',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups,
    ),
    (
      path: '/admin-approvals',
      label: 'Approvals',
      icon: Icons.how_to_reg_outlined,
      selectedIcon: Icons.how_to_reg,
    ),
    _more,
  ],
  AppRole.platformAdmin => const [
    _dashboard,
    (
      path: '/platform-pending',
      label: 'Pending',
      icon: Icons.pending_actions_outlined,
      selectedIcon: Icons.pending_actions,
    ),
    (
      path: '/platform-companies',
      label: 'Companies',
      icon: Icons.business_outlined,
      selectedIcon: Icons.business,
    ),
    (
      path: '/platform-logs',
      label: 'Logs',
      icon: Icons.list_alt_outlined,
      selectedIcon: Icons.list_alt,
    ),
    _more,
  ],
  AppRole.purchase => const [
    _dashboard,
    (
      path: '/purchase-sales',
      label: 'Approvals',
      icon: Icons.fact_check_outlined,
      selectedIcon: Icons.fact_check,
    ),
    (
      path: '/purchase-invoices',
      label: 'Invoices',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long,
    ),
    (
      path: '/stock',
      label: 'Stock',
      icon: Icons.inventory_2_outlined,
      selectedIcon: Icons.inventory_2,
    ),
    _more,
  ],
  null => const [_dashboard, _more],
};

int shellTabIndex(AppRole? role, String location) {
  if (role == AppRole.sales) return salesNavIndex(location);
  var section = sectionOf(location);
  if (section == '/purchase-invoice') section = '/purchase-invoices';
  final tabs = shellTabs(role);
  final index = tabs.indexWhere((tab) => tab.path == section);
  return index < 0 ? tabs.length - 1 : index;
}

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;
    final role = appRoleOf(ref.watch(authProvider).user);
    final unread = ref
        .watch(unreadCountProvider)
        .when(data: (count) => count, loading: () => 0, error: (_, _) => 0);
    // Watching this also connects chat, for roles that have it.
    final chat = canAccess('/chat', role) ? ref.watch(chatUnreadProvider) : 0;
    final tabs = shellTabs(role);
    final sandbox = ref
        .watch(sandboxProvider)
        .when(
          data: (value) => value,
          loading: () => false,
          error: (_, _) => false,
        );
    final media = MediaQuery.of(context);

    // Watching the teams also settles the team id that requests are sent with.
    var showTeams = false;
    if (role == AppRole.sales || role == AppRole.manager) {
      final teams = ref.watch(myTeamsProvider);
      showTeams =
          teams.hasError ||
          (teams.value != null && teams.value!.teams.length != 1);
    } else if (role == AppRole.md || role == AppRole.admin) {
      final teams = ref.watch(myTeamsProvider);
      showTeams = (teams.value?.teams.length ?? 0) > 1;
    }

    Widget icon(ShellTab tab, IconData data) => tab.path == '/more'
        ? Badge(
            isLabelVisible: unread + chat > 0,
            label: Text('${unread + chat}'),
            backgroundColor: context.desk.error,
            textColor: context.desk.textInverse,
            child: Icon(data),
          )
        : Icon(data);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (sandbox) const _SandboxBanner() else const SizedBox.shrink(),
          Expanded(
            child: MediaQuery(
              data: sandbox ? media.removePadding(removeTop: true) : media,
              child: LiveRefresh(
                onRefresh: () {
                  ref.invalidate(unreadCountProvider);
                  ref.invalidate(navBadgesProvider);
                },
                child: child,
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showTeams)
            const Material(
              child: Align(
                alignment: Alignment.centerRight,
                child: TeamSwitcher(),
              ),
            ),
          NavigationBar(
            selectedIndex: shellTabIndex(role, location),
            onDestinationSelected: (index) => context.go(tabs[index].path),
            destinations: [
              for (final tab in tabs)
                NavigationDestination(
                  icon: icon(tab, tab.icon),
                  selectedIcon: icon(tab, tab.selectedIcon),
                  label: context.t(tab.label),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SandboxBanner extends StatelessWidget {
  const _SandboxBanner();

  @override
  Widget build(BuildContext context) => Material(
    color: context.desk.warning,
    child: SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Text(
          context.t('Sandbox — changes do not affect production.'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: context.desk.textInverse),
        ),
      ),
    ),
  );
}
