import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/data/repositories/manager_repository.dart';

final managerDashboardProvider = FutureProvider.autoDispose<ManagerDashboard>(
  (ref) => ref.watch(managerRepositoryProvider).dashboard(),
);

final managerTeamOverviewProvider = FutureProvider.autoDispose<TeamOverview>(
  (ref) => ref.watch(managerRepositoryProvider).teamOverview(),
);

final managerRosterProvider =
    FutureProvider.autoDispose<List<({int id, String name})>>(
      (ref) => ref.watch(managerRepositoryProvider).roster(),
    );

final managerCompanyTeamsProvider =
    FutureProvider.autoDispose<List<({int id, String name})>>(
      (ref) => ref.watch(managerRepositoryProvider).companyTeams(),
    );

final managerMemberProvider = FutureProvider.autoDispose
    .family<MemberPerformance, int>(
      (ref, id) => ref.watch(managerRepositoryProvider).memberPerformance(id),
    );

final managerReportProvider = FutureProvider.autoDispose<ManagerReport>(
  (ref) => ref.watch(managerRepositoryProvider).report(),
);
