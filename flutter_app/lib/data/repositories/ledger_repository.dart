import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/catalog_json.dart';

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(apiClientProvider)),
);

typedef LedgerInfo = ({String slug, String name, bool canEdit});

typedef LedgerColumn = ({
  String key,
  String label,
  String? type,
  String? format,
});

class Ledger {
  Ledger.fromJson(Map<String, dynamic> json)
    : name = jsonField<String>(json, 'ledger_name'),
      canEdit = jsonField<bool>(json, 'can_edit'),
      columns = jsonList(json, 'columns')
          .map(
            (column) => (
              key: jsonField<String>(column, 'key'),
              label: jsonField<String>(column, 'label'),
              type: column['type'] as String?,
              format: column['format'] as String?,
            ),
          )
          .toList(),
      rows = jsonList(json, 'rows').map((row) {
        jsonField<int>(row, 'id');
        return row;
      }).toList();

  final String name;
  final bool canEdit;
  final List<LedgerColumn> columns;
  final List<Map<String, dynamic>> rows;
}

class LedgerRepository {
  LedgerRepository(this._api);

  final ApiClient _api;

  Future<List<LedgerInfo>> ledgers() async {
    final response = await _api.get(ApiEndpoints.ledgers);
    return jsonRows(response.data)
        .map(
          (row) => (
            slug: jsonField<String>(row, 'slug'),
            name: jsonField<String>(row, 'name'),
            canEdit: jsonField<bool>(row, 'can_edit'),
          ),
        )
        .toList();
  }

  Future<Ledger> ledger(String slug) async {
    final response = await _api.get(ApiEndpoints.ledgerBySlug(slug));
    return Ledger.fromJson(jsonObject(response.data));
  }

  Future<void> addEntry(String slug, Map<String, dynamic> data) =>
      _api.post(ApiEndpoints.ledgerBySlug(slug), data: {'data': data});

  /// Replaces the whole entry, so [data] must hold every field.
  Future<void> updateEntry(String slug, int id, Map<String, dynamic> data) =>
      _api.put(ApiEndpoints.ledgerEntry(slug, id), data: {'data': data});

  Future<void> deleteEntry(String slug, int id) =>
      _api.delete(ApiEndpoints.ledgerEntry(slug, id));
}
