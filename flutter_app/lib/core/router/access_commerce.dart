import 'package:perioxia_crm/core/router/access.dart';

const commerceAccess = <String, Set<AppRole>>{
  '/price-books': {AppRole.md, AppRole.purchase, AppRole.admin},
  '/quote-plans': {
    AppRole.sales,
    AppRole.manager,
    AppRole.md,
    AppRole.purchase,
    AppRole.admin,
  },
  '/approval-settings': {AppRole.md, AppRole.admin},
};
