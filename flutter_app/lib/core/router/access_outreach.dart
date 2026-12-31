import 'package:perioxia_crm/core/router/access.dart';

const _companySending = {AppRole.md, AppRole.admin};
const _mailUsers = {AppRole.sales, AppRole.manager, AppRole.md, AppRole.admin};
const _companyUsers = {
  AppRole.sales,
  AppRole.manager,
  AppRole.md,
  AppRole.purchase,
  AppRole.admin,
};

const outreachAccess = <String, Set<AppRole>>{
  '/campaigns': _companyUsers,
  '/mass-email': _companySending,
  '/settings/email': _mailUsers,
  '/settings/calendar': _mailUsers,
  '/settings/telephony': _companyUsers,
  '/settings/email-templates': _companySending,
  '/settings/whatsapp': _companySending,
  '/settings/lead-sheet': _companySending,
};
