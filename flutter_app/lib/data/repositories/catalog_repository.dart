import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/models/catalog_json.dart';

const _products = '/api/products';
const _priceBooks = '/api/price-books';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref.watch(apiClientProvider)),
);

typedef CatalogPage<T> = ({List<T> items, int? total});

/// Products, stock, price books and the client picker.
class CatalogRepository {
  CatalogRepository(this._api);

  final ApiClient _api;

  Future<CatalogPage<T>> _page<T>(
    String path,
    Map<String, dynamic> query,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final response = await _api.get(path, queryParameters: query);
    final body = jsonObject(response.data);
    return (
      items: jsonList(body, 'items').map(parse).toList(),
      total: jsonField<int>(body, 'total'),
    );
  }

  Future<CatalogPage<Product>> products({
    required int skip,
    required int limit,
    String search = '',
    String? kind,
    bool activeOnly = false,
  }) => _page(_products, {
    'skip': skip,
    'limit': limit,
    'active_only': activeOnly,
    if (search.isNotEmpty) 'q': search,
    'kind': ?kind,
  }, Product.fromJson);

  Future<Product> product(int id) async {
    final response = await _api.get('$_products/$id');
    return Product.fromJson(jsonObject(response.data));
  }

  Future<void> createProduct(Map<String, dynamic> body) =>
      _api.post(_products, data: body);

  Future<void> updateProduct(int id, Map<String, dynamic> body) =>
      _api.patch('$_products/$id', data: body);

  Future<void> deleteProduct(int id) => _api.delete('$_products/$id');

  Future<CatalogPage<StockItem>> stock({
    required int skip,
    required int limit,
    String search = '',
    bool lowStockOnly = false,
    bool inStockOnly = false,
  }) => _page(ApiEndpoints.inventory, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'search': search,
    if (lowStockOnly) 'low_stock_only': true,
    if (inStockOnly) 'in_stock_only': true,
  }, StockItem.fromJson);

  Future<void> createStockItem(Map<String, dynamic> body) =>
      _api.post(ApiEndpoints.inventory, data: body);

  Future<void> adjustStock(int id, int change, {String note = ''}) => _api.post(
    ApiEndpoints.inventoryAdjust(id),
    data: {'quantity_change': change, if (note.isNotEmpty) 'note': note},
  );

  /// The POST alias, as on the web: some hosting layers refuse DELETE.
  Future<void> deleteStockItem(int id) =>
      _api.post('${ApiEndpoints.inventory}/$id/delete');

  Future<List<PriceBook>> priceBooks() async {
    final response = await _api.get(
      _priceBooks,
      queryParameters: {'active_only': true},
    );
    return jsonList(
      jsonObject(response.data),
      'items',
    ).map(PriceBook.fromJson).toList();
  }

  /// Product id to price for one book.
  Future<Map<int, num>> bookPrices(int bookId) async {
    final response = await _api.get('$_priceBooks/$bookId');
    return {
      for (final entry in jsonList(jsonObject(response.data), 'entries'))
        jsonField<int>(entry, 'product_id'): jsonField<num>(
          entry,
          'unit_price',
        ),
    };
  }

  Future<CatalogPage<ClientOption>> clients({
    required int skip,
    required int limit,
    String search = '',
  }) => _page(ApiEndpoints.clients, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'search': search,
  }, ClientOption.fromJson);
}
