import 'package:perioxia_crm/core/router/access.dart';

const _rolePrefixes = {
  'sales',
  'manager',
  'md',
  'purchase',
  'admin',
  'platform',
};

/// The app route for a web link such as `/sales/leads/12`, or null when the app
/// has no screen this role may open.
String? appPathForWebLink(String? link, AppRole? role) {
  if (link == null) return null;
  final uri = Uri.tryParse(link);
  if (uri == null) return null;
  final parts = [...uri.pathSegments];
  if (parts.isEmpty) return null;
  if (parts.length > 1 && _rolePrefixes.contains(parts.first)) {
    parts.removeAt(0);
  }
  final id = parts.length > 1 ? int.tryParse(parts[1]) : null;
  final purchase = role == AppRole.purchase;
  final tab = uri.queryParameters['tab'];
  final search = uri.queryParameters['search'];
  final path = switch (parts.first) {
    'leads' ||
    'clients' ||
    'deals' ||
    'quotes' ||
    'accounts' ||
    'campaigns' => id == null ? '/${parts.first}' : '/${parts.first}/$id',
    'orders' => '/orders',
    'cases' => '/cases',
    'invoices' when id != null =>
      purchase ? '/purchase-invoice/$id' : '/invoices/$id',
    'invoices' when purchase => Uri(
      path: '/purchase-invoices',
      queryParameters: search == null ? null : {'search': search},
    ).toString(),
    'invoices' => '/invoices',
    'leaves' => '/settings/leave',
    'settings' when parts.length > 1 && parts[1] == 'leave' =>
      '/settings/leave',
    'settings' when parts.length > 1 && parts[1] == 'security' =>
      '/settings/2fa',
    'approvals' => Uri(
      path: role == AppRole.md ? '/sales-approvals' : '/admin-approvals',
      queryParameters: tab == null ? null : {'tab': tab},
    ).toString(),
    'requests' => '/platform-requests',
    'tasks' ||
    'follow-ups' ||
    'stock' ||
    'dashboard' ||
    'appointments' ||
    'conversations' ||
    'chat' => '/${parts.first}',
    _ => null,
  };
  return path != null && canAccess(path, role) ? path : null;
}
