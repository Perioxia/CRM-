import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/catalog_json.dart';
import 'package:perioxia_crm/data/models/quote.dart';

const _priceBooks = '/api/price-books';
const _quotePlans = '/api/quote-plans';
const _approvals = '/api/settings/approvals';

final commerceSettingsRepositoryProvider = Provider<CommerceSettingsRepository>(
  (ref) => CommerceSettingsRepository(ref.watch(apiClientProvider)),
);

class PriceBookSummary {
  PriceBookSummary.fromJson(Map<String, dynamic> json)
    : id = jsonField<int>(json, 'id'),
      name = jsonField<String>(json, 'name'),
      isDefault = jsonField<bool>(json, 'is_default'),
      isActive = jsonField<bool>(json, 'is_active'),
      entryCount = jsonField<int>(json, 'entry_count');

  final int id;
  final String name;
  final bool isDefault;
  final bool isActive;
  final int entryCount;
}

/// A book with its prices, product id to price.
class PriceBookDetail {
  PriceBookDetail.fromJson(Map<String, dynamic> json)
    : name = jsonField<String>(json, 'name'),
      prices = {
        for (final entry in jsonList(json, 'entries'))
          jsonField<int>(entry, 'product_id'): jsonField<num>(
            entry,
            'unit_price',
          ),
      };

  final String name;
  final Map<int, num> prices;
}

/// A row of the quote plans page, which also lists inactive ones.
class ManagedPlan {
  ManagedPlan.fromJson(Map<String, dynamic> json)
    : plan = QuotePlan.fromJson(json),
      isActive = jsonField<bool>(json, 'is_active');

  final QuotePlan plan;
  final bool isActive;
}

typedef ApprovalThresholds = ({String? dealAmount, num? discountPercent});

class CommerceSettingsRepository {
  CommerceSettingsRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get(path, queryParameters: query);
    return jsonObject(response.data);
  }

  Future<List<PriceBookSummary>> priceBooks() async => jsonList(
    await _get(_priceBooks, {'active_only': false}),
    'items',
  ).map(PriceBookSummary.fromJson).toList();

  Future<PriceBookDetail> priceBook(int id) async =>
      PriceBookDetail.fromJson(await _get('$_priceBooks/$id'));

  Future<void> createPriceBook(String name, {required bool isDefault}) =>
      _api.post(_priceBooks, data: {'name': name, 'is_default': isDefault});

  Future<void> setDefaultPriceBook(int id) =>
      _api.patch('$_priceBooks/$id', data: {'is_default': true});

  Future<void> deletePriceBook(int id) => _api.delete('$_priceBooks/$id');

  /// Replaces the book's prices: a product left out loses its price.
  Future<void> savePrices(int id, Map<int, num> prices) => _api.put(
    '$_priceBooks/$id/entries',
    data: {
      'entries': [
        for (final entry in prices.entries)
          {'product_id': entry.key, 'unit_price': entry.value},
      ],
    },
  );

  Future<List<ManagedPlan>> quotePlans() async => jsonList(
    await _get(_quotePlans),
    'items',
  ).map(ManagedPlan.fromJson).toList();

  Future<void> createQuotePlan(Map<String, dynamic> body) =>
      _api.post(_quotePlans, data: body);

  Future<void> deleteQuotePlan(int id) => _api.delete('$_quotePlans/$id');

  Future<ApprovalThresholds> approvalThresholds() async {
    final json = await _get(_approvals);
    return (
      dealAmount: jsonField<String?>(json, 'deal_approval_amount_threshold'),
      discountPercent: jsonField<num?>(
        json,
        'discount_approval_percent_threshold',
      ),
    );
  }

  Future<void> saveApprovalThresholds({
    required String? dealAmount,
    required num? discountPercent,
  }) => _api.put(
    _approvals,
    data: {
      'deal_approval_amount_threshold': dealAmount,
      'discount_approval_percent_threshold': discountPercent,
    },
  );
}
