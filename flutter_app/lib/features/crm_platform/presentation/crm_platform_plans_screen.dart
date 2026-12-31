import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class CrmPlatformPlansScreen extends ConsumerWidget {
  const CrmPlatformPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Plans'))),
      body: PlatformBody(
        child: AsyncView<List<PlatformPlan>>(
          value: ref.watch(crmPlatformPlansProvider),
          onRetry: () => ref.invalidate(crmPlatformPlansProvider),
          isEmpty: (plans) => plans.isEmpty,
          emptyTitle: 'No plans set up',
          emptyIcon: Icons.workspace_premium_outlined,
          data: (plans) => RefreshIndicator(
            onRefresh: () => ref.refresh(crmPlatformPlansProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final plan in plans)
                  AdminCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              plan.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            StatusBadge(
                              label: plan.isActive ? 'Active' : 'Disabled',
                            ),
                          ],
                        ),
                        Text(
                          context.t('{price} a month', {
                            'price': plan.currency == 'INR'
                                ? formatInr(plan.price)
                                : '${plan.currency} ${plan.price}',
                          }),
                        ),
                        Muted(
                          [
                            context.t('{count} users', {
                              'count': plan.maxUsers,
                            }),
                            context.t('{count} teams', {
                              'count': plan.maxTeams,
                            }),
                          ].join(' · '),
                        ),
                        Muted(
                          context.t('Storage: {value}', {
                            'value': plan.maxStorageGb == null
                                ? context.t('Unlimited')
                                : '${plan.maxStorageGb} GB',
                          }),
                        ),
                        Muted(
                          context.t('API requests a day: {value}', {
                            'value':
                                plan.maxApiRequests ?? context.t('Unlimited'),
                          }),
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
