import 'package:perioxia_crm/data/models/user.dart';

/// Post-login home. Sales field path is leads, not dashboard.
String homePathForUser(User? user) {
  if (user == null) return '/login';
  if (user.isPlatformAdmin) return '/platform-pending';
  if (user.isSales) return '/leads';
  return '/dashboard';
}

/// Sales bottom tabs: lead + follow-up + invoice, plus More.
const salesNavPaths = ['/leads', '/follow-ups', '/invoices', '/more'];

int salesNavIndex(String location) {
  if (location.startsWith('/leads')) return 0;
  if (location.startsWith('/follow-ups')) return 1;
  if (location.startsWith('/invoices') || location.startsWith('/orders')) {
    return 2;
  }
  return 3;
}
