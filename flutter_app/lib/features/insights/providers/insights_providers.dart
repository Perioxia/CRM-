import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';

final onboardingProvider = FutureProvider.autoDispose<Onboarding>(
  (ref) => ref.watch(insightsRepositoryProvider).onboarding(),
);

/// Keyed by the filter form's values.
final customReportProvider = FutureProvider.autoDispose
    .family<
      LeadReport,
      ({String? start, String? end, String? source, String? product})
    >(
      (ref, filters) => ref
          .watch(insightsRepositoryProvider)
          .customReport(
            ReportFilters(
              startDate: filters.start,
              endDate: filters.end,
              source: filters.source,
              product: filters.product,
              groupBy: 'source',
            ),
          ),
    );

final savedReportsProvider = FutureProvider.autoDispose<List<SavedReport>>(
  (ref) => ref.watch(insightsRepositoryProvider).savedReports(),
);

final reportRunProvider = FutureProvider.autoDispose
    .family<ReportResult, ({int id, ReportType type})>(
      (ref, report) => ref
          .watch(insightsRepositoryProvider)
          .runReport(report.id, report.type),
    );

final reportDashboardProvider = FutureProvider.autoDispose<ReportDashboard>(
  (ref) => ref.watch(insightsRepositoryProvider).dashboard(),
);

final reportScheduleProvider = FutureProvider.autoDispose<ReportSchedule>(
  (ref) => ref.watch(insightsRepositoryProvider).schedule(),
);

final mdClientSummaryProvider = FutureProvider.autoDispose<MdClientSummary>(
  (ref) => ref.watch(insightsRepositoryProvider).mdClientSummary(),
);
