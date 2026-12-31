import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/all_rows.dart';

final purchaseDashboardProvider = FutureProvider.autoDispose<PurchaseDashboard>(
  (ref) => ref.watch(purchaseRepositoryProvider).dashboard(),
);

final purchaseSaleDetailProvider = FutureProvider.autoDispose
    .family<SaleDetail, int>(
      (ref, id) => ref.watch(purchaseRepositoryProvider).sale(id),
    );

final purchaseInvoiceDetailProvider = FutureProvider.autoDispose
    .family<InvoiceDoc, int>(
      (ref, id) => ref.watch(purchaseRepositoryProvider).invoice(id),
    );

final purchaseMonitoringProvider =
    FutureProvider.autoDispose<PurchaseMonitoring>(
      (ref) => ref.watch(purchaseRepositoryProvider).monitoring(),
    );

/// The invoice and approval endpoints of purchase cannot search, so a search
/// reads every page first. [sale] rows are also found by their `SAL-` id.
Future<CatalogPage<InvoiceRow>> searchRows(
  PageLoader<InvoiceRow> fetch,
  String query, {
  bool sale = false,
}) {
  final needle = query.toLowerCase();
  return searchAll(
    fetch,
    (row) => [
      row.client,
      row.number,
      row.person,
      row.amount,
      if (sale) 'SAL-${row.id}',
    ].any((value) => '${value ?? ''}'.toLowerCase().contains(needle)),
  );
}
