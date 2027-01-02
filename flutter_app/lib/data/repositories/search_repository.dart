import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => SearchRepository(ref.watch(apiClientProvider)),
);

/// One row of `/api/search`: a lead, client or invoice.
class SearchResult {
  const SearchResult({
    required this.type,
    required this.id,
    required this.title,
    this.subtitle,
    this.status,
    this.url,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) => SearchResult(
    type: json['type'] as String,
    id: json['id'] as int,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String?,
    status: json['status'] as String?,
    url: json['url'] as String?,
  );

  final String type;
  final int id;
  final String title;
  final String? subtitle;
  final String? status;
  final String? url;
}

class SearchRepository {
  SearchRepository(this._api);

  final ApiClient _api;

  Future<List<SearchResult>> search(String query) async {
    final response = await _api.get<dynamic>(
      ApiEndpoints.search,
      queryParameters: {'q': query},
    );
    final data = response.data as Map<String, dynamic>;
    return [
      for (final item in data['results'] as List)
        SearchResult.fromJson(item as Map<String, dynamic>),
    ];
  }
}
