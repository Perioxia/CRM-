import 'package:perioxia_crm/core/router/access_crm.dart';
import 'package:perioxia_crm/core/router/access_commerce.dart';
import 'package:perioxia_crm/core/router/access_insights.dart';
import 'package:perioxia_crm/core/router/access_outreach.dart';
import 'package:perioxia_crm/core/router/access_settings.dart';
import 'package:perioxia_crm/core/router/access_public.dart';
import 'package:perioxia_crm/data/models/user.dart';

enum AppRole { sales, manager, md, purchase, admin, platformAdmin }

AppRole? appRoleOf(User? user) {
  if (user == null) return null;
  if (user.isPlatformAdmin) return AppRole.platformAdmin;
  return switch (user.role) {
    'sales' => AppRole.sales,
    'manager' => AppRole.manager,
    'md' => AppRole.md,
    'purchase' => AppRole.purchase,
    'admin' => AppRole.admin,
    _ => null,
  };
}

const _everyone = {...AppRole.values};
const _tenant = {
  AppRole.sales,
  AppRole.manager,
  AppRole.md,
  AppRole.purchase,
  AppRole.admin,
};
const _pipeline = {AppRole.sales, AppRole.manager, AppRole.md};
const _catalog = {AppRole.sales, AppRole.manager, AppRole.md, AppRole.purchase};
const _sales = {AppRole.sales};
const _manager = {AppRole.manager};
const _md = {AppRole.md};
const _purchase = {AppRole.purchase};
const _purchaseOrMd = {AppRole.purchase, AppRole.md};
const _admin = {AppRole.admin};
const _platform = {AppRole.platformAdmin};

/// Who may open each top-level path, from ROLE_NAVIGATION (Sidebar.jsx),
/// RouteGuard.jsx and the role folders of frontend/app. The router redirect,
/// the bottom tabs and the More menu all read this table. Every new route needs
/// an entry; paths below the first segment inherit it.
const routeAccess = <String, Set<AppRole>>{
  '/dashboard': _everyone,
  '/more': _everyone,
  '/notifications': _everyone,
  '/profile': _everyone,
  '/settings': _everyone,
  '/report-bug': _everyone,
  '/settings/security': _everyone,
  '/settings/leave': _tenant,
  '/finance-ledgers': _tenant,
  '/search': _catalog,
  '/chat': _tenant,
  '/assistant': _tenant,
  '/forecast': {AppRole.sales, AppRole.manager, AppRole.md, AppRole.admin},
  '/products': _tenant,
  '/stock': _catalog,
  '/leads': _pipeline,
  '/clients': _pipeline,
  '/accounts': _pipeline,
  '/deals': _pipeline,
  '/activity': _pipeline,
  '/appointments': _pipeline,
  '/conversations': _pipeline,
  '/invoices': _pipeline,
  // Listed for sales only; managers and the MD reach quotes from a deal.
  '/quotes': _pipeline,
  '/orders': _sales,
  '/follow-ups': _sales,
  '/sales-reports': _sales,
  '/tasks': {AppRole.sales, AppRole.manager},
  '/performance': {AppRole.sales, AppRole.md},
  '/team': _manager,
  '/team-leads': _manager,
  '/reports': _manager,
  '/manager-orders': _manager,
  '/revenue': _md,
  '/teams': _md,
  '/employee-lookup': _md,
  '/md-invoices': _md,
  '/md-points': _md,
  '/md-reports': _md,
  '/sales-approvals': _md,
  '/purchase-sales': _purchaseOrMd,
  '/purchase-monitoring': _purchaseOrMd,
  '/purchase-invoices': _purchase,
  '/purchase-invoice': _purchase,
  '/admin-users': _admin,
  '/admin-teams': _admin,
  '/admin-approvals': _admin,
  '/admin-hierarchy': _admin,
  '/admin-audit-log': _admin,
  '/admin-settings': _admin,
  '/platform-pending': _platform,
  '/platform-requests': _platform,
  '/platform-companies': _platform,
  '/platform-logs': _platform,
  '/platform-plans': _platform,
  '/platform-session': _platform,
  ...crmAccess,
  ...commerceAccess,
  ...insightsAccess,
  ...outreachAccess,
  ...settingsAccess,
  ...publicAccess,
};

/// The table key for a location: `/leads/12?tab=1` -> `/leads`. A screen
/// with a row of its own, such as `/settings/sso`, keeps both segments.
String sectionOf(String location) {
  final segments = Uri.parse(location).pathSegments;
  if (segments.isEmpty) return '/';
  if (segments.length > 1) {
    final nested = '/${segments[0]}/${segments[1]}';
    if (routeAccess.containsKey(nested)) return nested;
  }
  return '/${segments.first}';
}

bool canAccess(String location, AppRole? role) =>
    routeAccess[sectionOf(location)]?.contains(role) ?? false;
