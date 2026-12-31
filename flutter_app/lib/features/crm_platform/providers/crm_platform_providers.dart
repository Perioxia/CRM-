import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/data/repositories/crm_platform_repository.dart';

export 'package:perioxia_crm/core/network/platform_api_client.dart'
    show platformTokenPresentProvider;

final crmPlatformMetricsProvider = FutureProvider.autoDispose<PlatformMetrics>(
  (ref) => ref.watch(crmPlatformRepositoryProvider).metrics(),
);

final crmPlatformCompaniesProvider =
    FutureProvider.autoDispose<List<PlatformCompany>>(
      (ref) => ref.watch(crmPlatformRepositoryProvider).companies(),
    );

final crmPlatformPendingProvider =
    FutureProvider.autoDispose<List<PlatformCompany>>(
      (ref) => ref.watch(crmPlatformRepositoryProvider).pendingCompanies(),
    );

final crmPlatformCompanyDetailProvider = FutureProvider.autoDispose
    .family<PlatformCompanyDetail, int>(
      (ref, id) => ref.watch(crmPlatformRepositoryProvider).company(id),
    );

final crmPlatformLogsProvider = FutureProvider.autoDispose
    .family<({List<PlatformLog> logs, int total}), int>(
      (ref, days) => ref.watch(crmPlatformRepositoryProvider).logs(days),
    );

final crmPlatformPlansProvider = FutureProvider.autoDispose<List<PlatformPlan>>(
  (ref) => ref.watch(crmPlatformRepositoryProvider).plans(),
);

final crmPlatformAuthMeProvider = FutureProvider.autoDispose<PlatformOperator>(
  (ref) => ref.watch(crmPlatformRepositoryProvider).me(),
);
