import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_company_actions.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class CrmPlatformPendingScreen extends ConsumerWidget {
  const CrmPlatformPendingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Pending signups'))),
      body: PlatformBody(
        child: AsyncView<List<PlatformCompany>>(
          value: ref.watch(crmPlatformPendingProvider),
          onRetry: () => ref.invalidate(crmPlatformPendingProvider),
          isEmpty: (companies) => companies.isEmpty,
          emptyTitle: 'No pending companies',
          emptyIcon: Icons.pending_actions_outlined,
          data: (companies) => RefreshIndicator(
            onRefresh: () => ref.refresh(crmPlatformPendingProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final company in companies)
                  AdminCard(
                    key: ValueKey(company.id),
                    onTap: () =>
                        context.push('/platform-companies/${company.id}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          company.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Muted(
                          context.t('Requested {date}', {
                            'date': formatDateTime(company.requestedAt),
                          }),
                        ),
                        Muted(
                          context.t('Plan: {plan}', {
                            'plan': planName(company.planId),
                          }),
                        ),
                        const SizedBox(height: 8),
                        PlatformCompanyActions(
                          id: company.id,
                          name: company.name,
                          status: company.status,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
