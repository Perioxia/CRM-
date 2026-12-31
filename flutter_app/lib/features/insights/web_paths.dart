import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The app location for a web path a server response links to, or null when
/// there is nowhere to go from the director's dashboard.
String? appPathFor(String webPath) => switch (webPath) {
  '/md/revenue' => '/revenue',
  '/md/leads' => '/leads',
  '/md/sales' => '/performance',
  '/md/monitoring' => '/performance?tab=monitoring',
  '/md/clients' => '/clients',
  '/md/invoices' => '/md-invoices',
  '/md/points' => '/md-points',
  _ => null,
};

/// The director's bottom tabs are switched to; anything else opens on top.
void openPath(BuildContext context, String path) =>
    const {'/dashboard', '/revenue', '/leads', '/teams'}.contains(path)
    ? context.go(path)
    : context.push(path);
