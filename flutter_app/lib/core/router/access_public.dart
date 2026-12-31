import 'package:perioxia_crm/core/router/access.dart';

/// The public screens. The router also lets signed-out visitors through, by
/// `isPublicPath`.
const publicAccess = <String, Set<AppRole>>{
  '/f': _anyone,
  '/w': _anyone,
  '/c': _anyone,
  '/book': _anyone,
  '/p': _anyone,
  '/privacy': _anyone,
  '/about': _anyone,
};

const _anyone = {
  AppRole.sales,
  AppRole.manager,
  AppRole.md,
  AppRole.purchase,
  AppRole.admin,
  AppRole.platformAdmin,
};
