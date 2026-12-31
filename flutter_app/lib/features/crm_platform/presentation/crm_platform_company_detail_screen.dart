import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_company_actions.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class CrmPlatformCompanyDetailScreen extends ConsumerWidget {
  const CrmPlatformCompanyDetailScreen({super.key, required this.companyId});

  final int companyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Company'))),
      body: PlatformBody(
        child: AsyncView<PlatformCompanyDetail>(
          value: ref.watch(crmPlatformCompanyDetailProvider(companyId)),
          onRetry: () =>
              ref.invalidate(crmPlatformCompanyDetailProvider(companyId)),
          data: (company) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                company.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusBadge(label: statusLabel(company.status)),
              ),
              const SizedBox(height: 12),
              InfoRow(context.t('Plan'), planName(company.planId)),
              InfoRow(context.t('Created'), formatDate(company.createdAt)),
              if (company.approvedAt != null)
                InfoRow(context.t('Approved'), formatDate(company.approvedAt)),
              const SizedBox(height: 12),
              StatGrid([
                for (final (label, count) in company.statistics)
                  (context.t(label), '$count'),
              ]),
              const SizedBox(height: 20),
              PlatformCompanyActions(
                id: company.id,
                name: company.name,
                status: company.status,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
