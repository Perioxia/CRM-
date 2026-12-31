import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

int _share(int count, List<({int planId, int count})> plans) {
  final total = plans.fold(0, (sum, plan) => sum + plan.count);
  return total == 0 ? 0 : (count * 100 / total).round();
}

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
                    (
                      planName(plan.planId),
                      '${plan.count} · ${_share(plan.count, metrics.plans)}%',
                    ),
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
                const SizedBox(height: 12),
                for (final (icon, label, path) in const [
                  (
                    Icons.business_outlined,
                    'All companies',
                    '/platform-companies',
                  ),
                  (
                    Icons.workspace_premium_outlined,
                    'Plans',
                    '/platform-plans',
                  ),
                  (Icons.list_alt_outlined, 'Audit Logs', '/platform-logs'),
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(icon),
                    title: Text(context.t(label)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go(path),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
