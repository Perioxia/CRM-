import 'package:perioxia_crm/core/router/access.dart';

const _rolePrefixes = {'sales', 'manager', 'md', 'purchase', 'admin'};

/// The app route for a web link such as `/sales/leads/12`, or null when the app
/// has no screen this role may open.
String? appPathForWebLink(String? link, AppRole? role) {
  if (link == null) return null;
  final parts = [...?Uri.tryParse(link)?.pathSegments];
  if (parts.isEmpty) return null;
  if (parts.length > 1 && _rolePrefixes.contains(parts.first)) {
    parts.removeAt(0);
  }
  final id = parts.length > 1 ? int.tryParse(parts[1]) : null;
  final purchase = role == AppRole.purchase;
  final path = switch (parts.first) {
    'leads' ||
    'clients' ||
    'deals' => id == null ? '/${parts.first}' : '/${parts.first}/$id',
    'invoices' when id != null =>
      purchase ? '/purchase-invoice/$id' : '/invoices/$id',
    'invoices' when purchase => Uri(
      path: '/purchase-invoices',
      queryParameters: Uri.parse(link).queryParameters['search'] == null
          ? null
          : {'search': Uri.parse(link).queryParameters['search']},
    ).toString(),
    'invoices' => '/invoices',
    'leaves' => '/settings/leave',
    'settings' when parts.length > 1 && parts[1] == 'leave' =>
      '/settings/leave',
    'approvals' => Uri(
      path: role == AppRole.md ? '/sales-approvals' : '/admin-approvals',
      queryParameters: Uri.parse(link).queryParameters['tab'] == null
          ? null
          : {'tab': Uri.parse(link).queryParameters['tab']},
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
