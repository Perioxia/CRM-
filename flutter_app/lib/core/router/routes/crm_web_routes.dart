import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/features/cases/presentation/cases_screen.dart';

List<RouteBase> get crmWebRoutes => [
  GoRoute(path: '/cases', builder: (_, _) => const CasesScreen()),
];
