import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/storage/secure_storage.dart';
import 'package:perioxia_crm/data/models/team.dart';
import 'package:perioxia_crm/data/repositories/team_repository.dart';

final myTeamsProvider =
    AsyncNotifierProvider.autoDispose<MyTeamsNotifier, MyTeams>(
        MyTeamsNotifier.new);

class MyTeamsNotifier extends AsyncNotifier<MyTeams> {
  @override
  Future<MyTeams> build() async {
    final mine = await ref.watch(teamRepositoryProvider).getMyTeams();
    bool member(int? id) => mine.teams.any((team) => team.id == id);
    var active = int.tryParse(
        await SecureStorage.read(AppConstants.activeTeamKey) ?? '');
    if (!member(active)) {
      active = member(mine.activeTeamId) ? mine.activeTeamId : null;
      if (active == null) {
        await SecureStorage.delete(AppConstants.activeTeamKey);
      } else {
        await SecureStorage.write(AppConstants.activeTeamKey, '$active');
      }
    }
    return MyTeams(teams: mine.teams, activeTeamId: active);
  }

  /// Sends [teamId] with every later request and reloads team-scoped data.
  Future<void> select(int teamId) async {
    final scope = ref.read(dataScopeProvider.notifier);
    await SecureStorage.write(AppConstants.activeTeamKey, '$teamId');
    scope.reset();
  }
}
