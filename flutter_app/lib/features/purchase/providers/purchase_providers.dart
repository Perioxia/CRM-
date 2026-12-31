import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';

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

/// The purchase endpoints cannot search, so a search reads every page first.
Future<CatalogPage<InvoiceRow>> searchRows(
  Future<CatalogPage<InvoiceRow>> Function(int skip, int limit) fetch,
  String query,
) async {
  final rows = <InvoiceRow>[];
  while (true) {
    final page = await fetch(rows.length, 500);
    rows.addAll(page.items);
    if (page.items.isEmpty || rows.length >= (page.total ?? 0)) break;
  }
  final needle = query.toLowerCase();
  final matches = rows
      .where(
        (row) => [
          row.client,
          row.number,
          row.person,
          row.amount,
        ].any((value) => '${value ?? ''}'.toLowerCase().contains(needle)),
      )
      .toList();
  return (items: matches, total: matches.length);
}
