import 'package:perioxia_crm/core/router/access.dart';

const insightsAccess = <String, Set<AppRole>>{
  '/saved-reports': {
    AppRole.sales,
    AppRole.manager,
    AppRole.md,
    AppRole.purchase,
    AppRole.admin,
  },
  '/md-custom-report': {AppRole.md},
};
