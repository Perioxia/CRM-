import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/api_endpoints.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/data/models/team.dart';

final teamRepositoryProvider = Provider<TeamRepository>((ref) {
  return TeamRepository(ref.watch(apiClientProvider));
});

class TeamRepository {
  final ApiClient _api;

  TeamRepository(this._api);

  /// The teams the user may act as, and the one the server treats as active.
  Future<MyTeams> getMyTeams() async {
    final response = await _api.get(ApiEndpoints.myTeam);
    return MyTeams.fromJson(Map<String, dynamic>.from(response.data as Map));
  }
}
