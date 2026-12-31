import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

/// The pages the web reaches from Settings. The router drops what a role may
/// not open.
List<AppMenuItem> commerceWebMenu(AppRole role) => const [
  AppMenuItem('/price-books', 'Price books', Icons.sell_outlined),
  AppMenuItem('/quote-plans', 'Quote plans', Icons.list_alt_outlined),
  AppMenuItem(
    '/approval-settings',
    'Deal & discount approvals',
    Icons.verified_user_outlined,
  ),
];
