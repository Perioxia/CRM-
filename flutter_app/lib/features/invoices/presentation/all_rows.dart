import 'package:perioxia_crm/data/repositories/catalog_repository.dart';

typedef PageLoader<T> = Future<CatalogPage<T>> Function(int skip, int limit);

/// Reads every page, for figures and searches the server cannot work out.
Future<List<T>> allRows<T>(PageLoader<T> fetch) async {
  final rows = <T>[];
  while (true) {
    final page = await fetch(rows.length, 500);
    rows.addAll(page.items);
    if (page.items.isEmpty || rows.length >= (page.total ?? 0)) return rows;
  }
}

/// A search over every page, returned as one page.
Future<CatalogPage<T>> searchAll<T>(
  PageLoader<T> fetch,
  bool Function(T item) matches,
) async {
  final rows = (await allRows(fetch)).where(matches).toList();
  return (items: rows, total: rows.length);
}
