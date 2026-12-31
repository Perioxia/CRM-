import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_names.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/finance/presentation/financial_ledgers_screen.dart';
import 'package:perioxia_crm/features/finance/presentation/ledger_detail_screen.dart';
import 'package:perioxia_crm/features/orders/presentation/invoice_detail_screen.dart';
import 'package:perioxia_crm/features/orders/presentation/manager_orders_screen.dart';
import 'package:perioxia_crm/features/orders/presentation/orders_screen.dart';
import 'package:perioxia_crm/features/products/presentation/product_detail_screen.dart';
import 'package:perioxia_crm/features/products/presentation/products_screen.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_invoice_detail_screen.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_invoices_screen.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_monitoring_screen.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_sale_detail_screen.dart';
import 'package:perioxia_crm/features/purchase/presentation/purchase_sales_list_screen.dart';
import 'package:perioxia_crm/features/stock/presentation/stock_screen.dart';

List<RouteBase> get catalogRoutes => [
  GoRoute(
    path: '/orders',
    name: RouteNames.orders,
    builder: (_, state) => OrdersScreen(
      clientId: int.tryParse(state.uri.queryParameters['clientId'] ?? ''),
      clientName: state.uri.queryParameters['clientName'],
    ),
  ),
  GoRoute(
    path: '/manager-orders',
    name: RouteNames.managerOrders,
    builder: (_, _) => const ManagerOrdersScreen(),
  ),
  GoRoute(
    path: '/invoices',
    name: RouteNames.invoicesList,
    builder: (_, _) => const OrdersScreen(appBarTitle: 'Invoices'),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.invoiceDetail,
        builder: (_, state) =>
            withId(state, (id) => InvoiceDetailScreen(invoiceId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/products',
    builder: (_, _) => const ProductsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => ProductDetailScreen(productId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/stock',
    name: RouteNames.stock,
    builder: (_, _) => const StockScreen(),
  ),
  GoRoute(
    path: '/finance-ledgers',
    name: RouteNames.financeLedgers,
    builder: (_, _) => const FinancialLedgersScreen(),
    routes: [
      GoRoute(
        path: ':slug',
        name: RouteNames.ledgerDetail,
        builder: (_, state) =>
            LedgerDetailScreen(slug: state.pathParameters['slug']!),
      ),
    ],
  ),
  GoRoute(
    path: '/purchase-sales',
    name: RouteNames.purchaseSales,
    builder: (_, _) => const PurchaseSalesListScreen(),
    routes: [
      GoRoute(
        path: ':id',
        name: RouteNames.purchaseSaleDetail,
        builder: (_, state) =>
            withId(state, (id) => PurchaseSaleDetailScreen(saleId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/purchase-invoices',
    name: RouteNames.purchaseInvoices,
    builder: (_, state) => PurchaseInvoicesScreen(
      initialStatusFilter: state.extra is String ? state.extra as String : null,
      initialSearch: state.uri.queryParameters['search'] ?? '',
    ),
  ),
  GoRoute(
    path: '/purchase-invoice/:id',
    name: RouteNames.purchaseInvoiceDetail,
    builder: (_, state) =>
        withId(state, (id) => PurchaseInvoiceDetailScreen(invoiceId: id)),
  ),
  GoRoute(
    path: '/purchase-monitoring',
    name: RouteNames.purchaseMonitoring,
    builder: (_, _) => const PurchaseMonitoringScreen(),
  ),
];
