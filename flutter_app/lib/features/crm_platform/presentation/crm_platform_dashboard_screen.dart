import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class CrmPlatformDashboardScreen extends ConsumerWidget {
  const CrmPlatformDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Perioxia platform')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: PlatformBody(
        child: AsyncView<PlatformMetrics>(
          value: ref.watch(crmPlatformMetricsProvider),
          onRetry: () => ref.invalidate(crmPlatformMetricsProvider),
          data: (metrics) => RefreshIndicator(
            onRefresh: () => ref.refresh(crmPlatformMetricsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final (title, counts) in [
                  ('Companies', metrics.companies),
                  ('Users', metrics.users),
                  ('All companies together', metrics.business),
                ]) ...[
                  SectionTitle(context.t(title)),
                  StatGrid([
                    for (final (label, count) in counts)
                      (context.t(label), '$count'),
                  ]),
                ],
                SectionTitle(context.t('Plans')),
                StatGrid([
                  for (final plan in metrics.plans)
                    (planName(plan.planId), '${plan.count}'),
                ]),
                const SizedBox(height: 20),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: () => context.go('/platform-pending'),
                  icon: const Icon(Icons.how_to_reg_outlined),
                  label: Text(context.t('Review pending companies')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
