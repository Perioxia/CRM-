import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class MdDashboardScreen extends ConsumerWidget {
  const MdDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Executive Dashboard')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<MdDashboard>(
        value: ref.watch(mdDashboardProvider),
        onRetry: () => ref.invalidate(mdDashboardProvider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () => ref.refresh(mdDashboardProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatGrid([
                for (final kpi in dashboard.kpis)
                  (context.t(kpi.label), rupeeText(kpi.value)),
              ]),
              SectionTitle(context.t('Lead pipeline')),
              for (final stage in dashboard.stages)
                InfoRow(context.t(stage.stage), '${stage.count}'),
              SectionTitle(context.t('Invoices')),
              for (final health in dashboard.invoiceHealth)
                InfoRow(context.t(health.name), '${health.count}'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  ActionChip(
                    avatar: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(context.t('Revenue')),
                    onPressed: () => context.go('/revenue'),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.groups_outlined, size: 18),
                    label: Text(context.t('Teams')),
                    onPressed: () => context.go('/teams'),
                  ),
                ],
              ),
              SectionTitle(context.t('Needs attention')),
              for (final item in dashboard.brief)
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t(item.title),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Muted(item.summary),
                    ],
                  ),
                ),
              SectionTitle(context.t('Trend watch')),
              for (final trend in dashboard.trends)
                InfoRow(context.t(trend.name), trend.delta),
            ],
          ),
        ),
      ),
    );
  }
}
