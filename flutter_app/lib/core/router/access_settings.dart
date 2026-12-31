import 'package:perioxia_crm/core/router/access.dart';

const _companySetup = {AppRole.md, AppRole.admin};
const _companyUsers = {
  AppRole.sales,
  AppRole.manager,
  AppRole.md,
  AppRole.purchase,
  AppRole.admin,
};

const settingsAccess = <String, Set<AppRole>>{
  '/modules': _companyUsers,
  '/settings/privacy': _companyUsers,
  '/settings/api-keys': _companySetup,
  '/settings/webhooks': _companySetup,
  '/settings/sso': _companySetup,
  '/settings/accounting': _companySetup,
  '/settings/einvoice': _companySetup,
  '/settings/territories': _companySetup,
  '/settings/sandbox': _companySetup,
  '/settings/scoring': _companySetup,
  '/settings/predictions': _companySetup,
  '/settings/marketplace': _companySetup,
  '/settings/modules': _companySetup,
};
