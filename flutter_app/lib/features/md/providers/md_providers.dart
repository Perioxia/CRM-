import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';

final mdDashboardProvider = FutureProvider.autoDispose<MdDashboard>(
  (ref) => ref.watch(mdRepositoryProvider).dashboard(),
);

final mdRevenueProvider = FutureProvider.autoDispose<MdRevenue>(
  (ref) => ref.watch(mdRepositoryProvider).revenue(),
);

final mdTeamsProvider = FutureProvider.autoDispose<List<MdTeam>>(
  (ref) => ref.watch(mdRepositoryProvider).teams(),
);

final mdSalesProvider = FutureProvider.autoDispose<MdSales>(
  (ref) => ref.watch(mdRepositoryProvider).sales(),
);

final mdMonitoringProvider = FutureProvider.autoDispose<MdMonitoring>(
  (ref) => ref.watch(mdRepositoryProvider).monitoring(),
);

final mdEmployeeDetailProvider = FutureProvider.autoDispose
    .family<MdEmployeeDetail, int>(
      (ref, userId) => ref.watch(mdRepositoryProvider).employee(userId),
    );

/// Keyed by `30d`, `year` or `all`.
final mdPointsProvider = FutureProvider.autoDispose.family<MdPoints, String>(
  (ref, period) => ref.watch(mdRepositoryProvider).points(period),
);

final mdMonthlyPerformanceProvider = FutureProvider.autoDispose
    .family<List<MdLeader>, DateTime>(
      (ref, month) => ref.watch(mdRepositoryProvider).monthlyPerformance(month),
    );
