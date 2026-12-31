import 'package:perioxia_crm/core/router/access.dart';

const crmAccess = <String, Set<AppRole>>{
  '/cases': {
    AppRole.sales,
    AppRole.manager,
    AppRole.md,
    AppRole.purchase,
    AppRole.admin,
  },
};
