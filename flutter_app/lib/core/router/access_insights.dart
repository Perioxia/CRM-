import 'package:perioxia_crm/core/router/access.dart';

const insightsAccess = <String, Set<AppRole>>{
  // ROLE_NAVIGATION lists saved reports for these three.
  '/saved-reports': {AppRole.manager, AppRole.md, AppRole.admin},
  '/md-custom-report': {AppRole.md},
};
