import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/admin_company.dart';
import 'package:perioxia_crm/data/repositories/company_admin_repository.dart';

final companyAdminDashboardProvider =
    FutureProvider.autoDispose<AdminDashboard>(
      (ref) => ref.watch(companyAdminRepositoryProvider).dashboard(),
    );

final companyAdminTeamListProvider =
    FutureProvider.autoDispose<List<AdminTeam>>(
      (ref) => ref.watch(companyAdminRepositoryProvider).allTeams(),
    );

final companyAdminUserDetailProvider = FutureProvider.autoDispose
    .family<AdminUserDetail, int>(
      (ref, id) => ref.watch(companyAdminRepositoryProvider).user(id),
    );

final companyAdminTeamDetailProvider = FutureProvider.autoDispose
    .family<AdminTeamDetail, int>(
      (ref, id) => ref.watch(companyAdminRepositoryProvider).team(id),
    );

final companyAdminTransfersProvider =
    FutureProvider.autoDispose<List<TransferRequest>>(
      (ref) => ref.watch(companyAdminRepositoryProvider).pendingTransfers(),
    );

final companyAdminHierarchyProvider =
    FutureProvider.autoDispose<List<AdminTeamDetail>>(
      (ref) => ref.watch(companyAdminRepositoryProvider).hierarchy(),
    );

final companyAdminSettingsProvider =
    FutureProvider.autoDispose<CompanySettings>(
      (ref) => ref.watch(companyAdminRepositoryProvider).settings(),
    );
