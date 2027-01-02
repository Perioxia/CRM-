import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/router/app_router.dart';
import 'package:perioxia_crm/core/router/routes/public_web_routes.dart';
import 'package:perioxia_crm/core/router/sales_home.dart';
import 'package:perioxia_crm/data/models/user.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';
import 'package:perioxia_crm/features/shell/app_shell.dart';

import 'fixtures.dart';

const _allowed = <AppRole, List<String>>{
  AppRole.sales: [
    '/dashboard', '/leads/4', '/clients', '/tasks', '/follow-ups', '/orders', //
    '/invoices/2', '/stock', '/performance', '/quotes', '/conversations',
  ],
  AppRole.manager: [
    '/dashboard', '/team/3', '/leads', '/clients', '/tasks', '/deals', //
    '/reports', '/manager-orders', '/stock', '/appointments',
  ],
  AppRole.md: [
    '/dashboard', '/revenue', '/teams', '/employee-lookup/2', '/leads', //
    '/md-invoices', '/md-points', '/md-reports', '/performance', '/stock', //
    '/sales-approvals',
  ],
  AppRole.purchase: [
    '/dashboard', '/purchase-sales/1', '/purchase-invoices', //
    '/purchase-invoice/9', '/purchase-monitoring', '/stock', '/assistant',
  ],
  AppRole.admin: [
    '/dashboard', '/admin-users/7', '/admin-teams', '/admin-approvals', //
    '/admin-hierarchy', '/admin-audit-log', '/admin-settings', '/products',
  ],
  AppRole.platformAdmin: [
    '/dashboard', '/platform-pending', '/platform-companies/1', //
    '/platform-logs', '/platform-plans', '/platform-session',
  ],
};

const _refused = <AppRole, List<String>>{
  AppRole.sales: [
    '/team',
    '/revenue',
    '/admin-users',
    '/purchase-sales',
    '/settings/whatsapp',
    '/settings/lead-sheet',
  ],
  AppRole.manager: [
    '/follow-ups',
    '/revenue',
    '/orders',
    '/platform-logs',
    '/settings/whatsapp',
    '/settings/lead-sheet',
  ],
  AppRole.md: ['/tasks', '/team', '/admin-users', '/follow-ups'],
  AppRole.purchase: [
    '/leads',
    '/clients',
    '/admin-teams',
    '/conversations',
    '/settings/whatsapp',
    '/settings/lead-sheet',
  ],
  AppRole.admin: [
    '/leads',
    '/clients',
    '/tasks',
    '/stock',
    '/search',
    '/platform-logs',
  ],
  AppRole.platformAdmin: [
    '/leads',
    '/admin-users',
    '/assistant',
    '/stock',
    '/search',
    '/settings/leave',
    '/finance-ledgers/main',
    '/mass-email',
    '/settings/email',
    '/settings/calendar',
    '/settings/email-templates',
    '/saved-reports',
  ],
};

const _shared = [
  '/more',
  '/profile',
  '/settings/2fa',
  '/settings/security',
  '/notifications',
  '/report-bug',
];

const _tenantShared = [
  '/settings/leave',
  '/finance-ledgers/main',
  '/mass-email',
  '/settings/email',
  '/settings/calendar',
  '/settings/email-templates',
  '/saved-reports',
];

Iterable<String> _paths(List<RouteBase> routes) =>
    routes.whereType<GoRoute>().map((route) => route.path);

void main() {
  test('roles map from the user', () {
    for (final role in AppRole.values) {
      expect(appRoleOf(userFor(role)), role);
    }
    expect(appRoleOf(null), isNull);
    expect(
      appRoleOf(const User(id: 1, email: 'a', fullName: 'a', role: 'intern')),
      isNull,
    );
  });

  test('each role opens its own pages and is sent home from the others', () {
    for (final role in AppRole.values) {
      final auth = signedIn(role);
      final shared = [
        ..._shared,
        if (role != AppRole.platformAdmin) ..._tenantShared,
        if (role == AppRole.md || role == AppRole.admin) ...[
          '/settings/whatsapp',
          '/settings/lead-sheet',
        ],
        if (role != AppRole.admin && role != AppRole.platformAdmin) '/search',
      ];
      for (final path in [..._allowed[role]!, ...shared]) {
        expect(canAccess(path, role), isTrue, reason: '$role $path');
        expect(authRedirect(auth, path), isNull, reason: '$role $path');
      }
      for (final path in _refused[role]!) {
        expect(
          authRedirect(auth, path),
          homePathForUser(auth.user),
          reason: '$role $path',
        );
      }
    }
  });

  test('every registered route is in the access table', () {
    final paths = [..._paths(shellRoutes), ..._paths(publicWebRoutes)];
    expect(paths, isNotEmpty);
    for (final path in paths) {
      expect(routeAccess, contains(sectionOf(path)), reason: path);
    }
  });

  test('menus and bottom tabs only offer pages the role can open', () {
    for (final role in AppRole.values) {
      final registered = {..._paths(shellRoutes), ..._paths(publicWebRoutes)};
      final items = menuSections(role).expand((section) => section.items);
      expect(items, isNotEmpty, reason: '$role');
      for (final item in items) {
        expect(
          canAccess(item.path, role),
          isTrue,
          reason: '$role ${item.path}',
        );
        expect(registered, contains(item.path), reason: '$role ${item.path}');
      }
      for (final tab in shellTabs(role)) {
        expect(canAccess(tab.path, role), isTrue, reason: '$role ${tab.path}');
      }
      expect(canAccess(homePathForUser(userFor(role)), role), isTrue);
    }
  });

  test('menus follow the web navigation', () {
    Set<String> menu(AppRole role) => {
      for (final section in menuSections(role))
        for (final item in section.items) item.path,
    };
    expect(menu(AppRole.sales), contains('/follow-ups'));
    expect(menu(AppRole.sales), isNot(contains('/team')));
    expect(menu(AppRole.manager), containsAll(['/team', '/reports']));
    expect(
      menu(AppRole.md),
      containsAll(['/revenue', '/md-invoices', '/sales-approvals']),
    );
    expect(menu(AppRole.admin), isNot(contains('/sales-approvals')));
    expect(menu(AppRole.md), isNot(contains('/purchase-sales')));
    expect(menu(AppRole.purchase), contains('/purchase-monitoring'));
    expect(menu(AppRole.admin), isNot(contains('/leads')));
    expect(menu(AppRole.platformAdmin), isNot(contains('/assistant')));
  });

  test('selected tab follows the location', () {
    expect(shellTabIndex(AppRole.sales, '/invoices/3'), 2);
    expect(shellTabIndex(AppRole.manager, '/team/3'), 1);
    expect(shellTabIndex(AppRole.md, '/teams'), 3);
    expect(shellTabIndex(AppRole.purchase, '/purchase-invoice/9'), 2);
    expect(shellTabIndex(AppRole.admin, '/profile'), 4);
  });

  test('session states decide the signed-out screens', () {
    const offline = AuthState(status: AuthStatus.offline);
    expect(authRedirect(offline, '/leads'), '/offline');
    expect(authRedirect(offline, '/offline'), isNull);
    const signedOut = AuthState(status: AuthStatus.unauthenticated);
    expect(authRedirect(signedOut, '/offline'), '/login');
    expect(authRedirect(signedOut, '/signup'), isNull);
    expect(authRedirect(signedIn(AppRole.sales), '/offline'), '/leads');
    expect(authRedirect(signedIn(AppRole.sales), '/login'), '/leads');
    expect(authRedirect(signedIn(AppRole.sales), '/no-such-page'), isNull);
    expect(authRedirect(const AuthState(), '/leads'), isNull);
  });
}
