import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

const _deals = '/api/deals';
const _products = '/api/products';
const _savedFilters = '/api/saved-filters';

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

  /// The signed-in person's saved deal views.
  Future<List<SavedView>> savedViews() async =>
      (await _getPage(_savedFilters, {}, SavedView.fromJson)).items;

  Future<void> saveView(String name, {String view = '', int? pipelineId}) =>
      _api.post<dynamic>(
        _savedFilters,
        data: {
          'name': name,
          'object_type': 'deal',
          'filters': {
            if (view.isNotEmpty) 'view': view,
            'pipeline_id': ?pipelineId,
          },
        },
      );

  Future<int> createPipeline(String name) async {
    final response = await _api.post<Map<String, dynamic>>(
      '$_deals/pipelines',
      data: {'name': name},
    );
    return response.data!['id'] as int;
  }

  Future<void> setBlueprint(int pipelineId, bool enabled) =>
      _api.patch<dynamic>(
        '$_deals/pipelines/$pipelineId',
        data: {'blueprint_enabled': enabled},
      );

  Future<void> setRequiredFields(int stageId, List<String> fields) =>
      _api.patch<dynamic>(
        '$_deals/stages/$stageId',
        data: {'required_fields': fields},
      );

  /// Returns the public path of the new link; any older link stops working.
  Future<String> createQuoteShare(int quoteId) async {
    final response = await _api.post<Map<String, dynamic>>(
      '/api/quotes/$quoteId/share',
    );
    return response.data!['url'] as String;
  }

  Future<void> revokeQuoteShare(int quoteId) =>
      _api.delete<dynamic>('/api/quotes/$quoteId/share');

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

class SavedView {
  const SavedView({
    required this.id,
    required this.name,
    required this.view,
    this.pipelineId,
  });

  final int id;
  final String name;

  /// Empty for all deals, else `due_today` or `rotting`.
  final String view;
  final int? pipelineId;

  factory SavedView.fromJson(Map<String, dynamic> json) {
    final filters = json['filters'] as Map<String, dynamic>;
    return SavedView(
      id: json['id'] as int,
      name: json['name'] as String,
      view: filters['view'] as String? ?? '',
      pipelineId: filters['pipeline_id'] as int?,
    );
  }
}
