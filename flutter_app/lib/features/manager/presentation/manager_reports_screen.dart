import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/admin_manager.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/dashboard/presentation/sales_reports_screen.dart';
import 'package:perioxia_crm/features/manager/providers/manager_dashboard_provider.dart';

/// The web's reports page with the team's figures by rep under it.
class ManagerReportsScreen extends ConsumerWidget {
  const ManagerReportsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SalesReportsScreen(
    title: 'Team reports',
    onRefresh: () => ref.invalidate(managerReportProvider),
    extra: ref
        .watch(managerReportProvider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Column(
            children: [
              Text(context.t(errorMessage(error))),
              TextButton(
                onPressed: () => ref.invalidate(managerReportProvider),
                child: Text(context.t('Retry')),
              ),
            ],
          ),
          data: (report) => _byRep(context, report),
        ),
  );

  Widget _byRep(BuildContext context, ManagerReport report) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(context.t('By rep')),
      StatGrid([
        (context.t('Team leads'), '${report.leads}'),
        (context.t('Converted'), '${report.converted}'),
        (context.t('Win rate'), '${report.conversionRate}%'),
        (context.t('Paid revenue'), formatInr(report.revenue)),
      ]),
      const SizedBox(height: 8),
      if (report.members.isEmpty)
        Muted(context.t('No sales executives in this team')),
      for (final member in report.members)
        AdminCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                member.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Muted(
                context.t('{leads} leads · {converted} converted', {
                  'leads': member.leads,
                  'converted': member.converted,
                }),
              ),
            ],
          ),
        ),
    ],
  );
}
