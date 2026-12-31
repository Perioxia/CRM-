import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

const _deals = '/api/deals';
const _products = '/api/products';

final dealRepositoryProvider = Provider<DealRepository>(
  (ref) => DealRepository(ref.watch(apiClientProvider)),
);

class DealRepository {
  DealRepository(this._api);

  final ApiClient _api;

  Future<Map<String, dynamic>> _getMap(
    String path, [
    Map<String, dynamic>? query,
  ]) async {
    final response = await _api.get<Map<String, dynamic>>(
      path,
      queryParameters: query,
    );
    return response.data!;
  }

  Future<PageResult<T>> _getPage<T>(
    String path,
    Map<String, dynamic> query,
    T Function(Map<String, dynamic>) parse,
  ) async {
    final data = await _getMap(path, query);
    return (
      items: [
        for (final row in data['items'] as List)
          parse(row as Map<String, dynamic>),
      ],
      total: data['total'] as int?,
    );
  }

  Future<List<Pipeline>> pipelines() async =>
      (await _getPage('$_deals/pipelines', {}, Pipeline.fromJson)).items;

  Future<List<DealStage>> stages(int pipelineId) async => (await _getPage(
    '$_deals/stages',
    {'pipeline_id': pipelineId},
    DealStage.fromJson,
  )).items;

  Future<DealBoard> board({int? pipelineId, String view = ''}) async =>
      DealBoard.fromJson(
        await _getMap('$_deals/board', {
          'pipeline_id': ?pipelineId,
          if (view.isNotEmpty) 'view': view,
        }),
      );

  Future<PageResult<Deal>> list({
    required int skip,
    required int limit,
    int? pipelineId,
    String view = '',
  }) => _getPage(_deals, {
    'skip': skip,
    'limit': limit,
    'pipeline_id': ?pipelineId,
    if (view.isNotEmpty) 'view': view,
  }, Deal.fromJson);

  Future<Deal> get(int id) async => Deal.fromJson(await _getMap('$_deals/$id'));

  Future<DealScore> score(int id) async =>
      DealScore.fromJson(await _getMap('$_deals/$id/score'));

  Future<DealPrediction> prediction(int id) async =>
      DealPrediction.fromJson(await _getMap('$_deals/$id/prediction'));

  Future<PageResult<ActivityItem>> activity(
    int id, {
    int skip = 0,
    int limit = 30,
  }) => _getPage(ApiEndpoints.timeline('deal', id), {
    'skip': skip,
    'limit': limit,
  }, ActivityItem.fromJson);

  Future<void> create(Map<String, dynamic> data) =>
      _api.post<dynamic>(_deals, data: data);

  Future<void> update(int id, Map<String, dynamic> data) =>
      _api.patch<dynamic>('$_deals/$id', data: data);

  Future<void> moveStage(int id, int stageId) =>
      _api.patch<dynamic>('$_deals/$id/stage', data: {'stage_id': stageId});

  Future<void> approve(int id) => _api.post<dynamic>('$_deals/$id/approve');

  Future<void> reject(int id) => _api.post<dynamic>('$_deals/$id/reject');

  Future<void> scheduleNextTask({
    required int dealId,
    required String title,
    required String dueDate,
    int? assigneeId,
  }) => _api.post<dynamic>(
    ApiEndpoints.tasks,
    data: {
      'title': title,
      'due_date': dueDate,
      'deal_id': dealId,
      'assigned_to_id': ?assigneeId,
    },
  );

  Future<PageResult<ClientRef>> clients({
    required String search,
    required int skip,
    required int limit,
  }) => _getPage(ApiEndpoints.clients, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'search': search,
  }, ClientRef.fromJson);

  Future<ClientRef> client(int id) async =>
      ClientRef.fromJson(await _getMap(ApiEndpoints.clientById(id)));

  Future<PageResult<ProductRef>> products({
    required String search,
    required int skip,
    required int limit,
  }) => _getPage(_products, {
    'skip': skip,
    'limit': limit,
    if (search.isNotEmpty) 'q': search,
  }, ProductRef.fromJson);
}
