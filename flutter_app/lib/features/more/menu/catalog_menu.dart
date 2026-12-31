import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> catalogMenu(AppRole role) => [
  const AppMenuItem('/orders', 'My Orders', Icons.receipt_long_outlined),
  if (role == AppRole.sales)
    const AppMenuItem('/invoices', 'Invoices', Icons.description_outlined),
  const AppMenuItem(
    '/manager-orders',
    'Team orders',
    Icons.receipt_long_outlined,
  ),
  if (role == AppRole.purchase) ...const [
    AppMenuItem(
      '/purchase-sales',
      'Sales approvals',
      Icons.fact_check_outlined,
    ),
    AppMenuItem(
      '/purchase-invoices',
      'Invoice Management',
      Icons.receipt_long_outlined,
    ),
    AppMenuItem(
      '/purchase-monitoring',
      'Purchase Monitoring',
      Icons.analytics_outlined,
    ),
  ],
  const AppMenuItem('/products', 'Products', Icons.shopping_bag_outlined),
  const AppMenuItem('/stock', 'Stock', Icons.inventory_2_outlined),
  // The server gives a platform admin no ledgers.
  if (role != AppRole.platformAdmin)
    const AppMenuItem(
      '/finance-ledgers',
      'Financial Ledgers',
      Icons.menu_book_outlined,
    ),
];
