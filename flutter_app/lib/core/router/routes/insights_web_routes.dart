import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/features/insights/presentation/md_custom_report_screen.dart';
import 'package:perioxia_crm/features/insights/presentation/saved_reports_screen.dart';

List<RouteBase> get insightsWebRoutes => [
  GoRoute(
    path: '/saved-reports',
    builder: (_, _) => const SavedReportsScreen(),
  ),
  GoRoute(
    path: '/md-custom-report',
    builder: (_, _) => const MdCustomReportScreen(),
  ),
];
