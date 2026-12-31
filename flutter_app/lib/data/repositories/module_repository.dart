import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/sales_json.dart';
import 'package:perioxia_crm/data/models/settings.dart';

final moduleRepositoryProvider = Provider<ModuleRepository>(
  (ref) => ModuleRepository(ref.watch(apiClientProvider)),
);

/// Company-defined modules (`/api/modules`), their fields and their records.
class ModuleRepository {
  ModuleRepository(this._api);

  final ApiClient _api;
  static const _base = '/api/modules';

  Future<List<T>> _rows<T>(
    String path,
    T Function(Map<String, dynamic>) parse, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get<dynamic>(path, queryParameters: query);
    return jsonRows(jsonObject(response.data)['items'], parse);
  }

  /// [all] includes inactive modules, which only the admin and MD may ask for.
  Future<List<CustomModule>> modules({bool all = false}) => _rows(
    _base,
    CustomModule.fromJson,
    all ? {'include_inactive': true} : null,
  );

  Future<int> create(String name, String slug) async {
    final response = await _api.post<dynamic>(
      _base,
      data: {'name': name, 'slug': slug},
    );
    return jsonObject(response.data)['id'] as int;
  }

  Future<void> setActive(int id, bool active) async {
    await _api.patch<dynamic>('$_base/$id', data: {'is_active': active});
  }

  Future<void> delete(int id) async {
    await _api.delete<dynamic>('$_base/$id');
  }

  Future<List<FieldDef>> fields(int id) =>
      _rows('$_base/$id/fields', FieldDef.fromJson);

  Future<void> addField(int id, Map<String, dynamic> body) async {
    await _api.post<dynamic>('$_base/$id/fields', data: body);
  }

  Future<List<ModuleRecord>> records(int id) =>
      _rows('$_base/$id/records', ModuleRecord.fromJson);

  Future<void> addRecord(
    int id,
    String title,
    Map<String, Object?> values,
  ) async {
    await _api.post<dynamic>(
      '$_base/$id/records',
      data: {'title': title, 'values': values},
    );
  }

  Future<void> deleteRecord(int id, int recordId) async {
    await _api.delete<dynamic>('$_base/$id/records/$recordId');
  }
}
