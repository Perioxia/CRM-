import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/purchase/presentation/metric_grid.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The invoice status each dashboard KPI id counts.
const _kpiStatus = {1: 'Pending', 2: 'Paid', 3: 'Overdue', 4: 'Draft'};

class PurchaseDashboardScreen extends ConsumerWidget {
  const PurchaseDashboardScreen({super.key});

  Future<void> _reload(WidgetRef ref) {
    ref.invalidate(purchaseMonitoringProvider);
    return settleRefresh(ref.refresh(purchaseDashboardProvider.future));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Purchase')),
        actions: [
          IconButton(
            tooltip: context.t('Notifications'),
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () => context.push('/notifications'),
          ),
        ],
      ),
      body: AsyncView<PurchaseDashboard>(
        value: ref.watch(purchaseDashboardProvider),
        onRetry: () => ref.invalidate(purchaseDashboardProvider),
        data: (dashboard) => RefreshIndicator(
          onRefresh: () => _reload(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(context, ref, dashboard),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    WidgetRef ref,
    PurchaseDashboard dashboard,
  ) {
    final total = dashboard.health.fold(0, (sum, h) => sum + h.count);
    final colors = {
      'Paid': context.desk.success,
      'Pending': context.desk.warning,
      'Overdue': context.desk.error,
      'Draft': context.desk.info,
    };
    return [
      MetricGrid([
        for (final kpi in dashboard.kpis)
          Metric(
            kpi.label,
            formatQuantity(kpi.value),
            onTap: () =>
                context.push('/purchase-invoices', extra: _kpiStatus[kpi.id]),
          ),
      ]),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: () => context.go('/purchase-sales'),
            icon: const Icon(Icons.fact_check_outlined, size: 18),
            label: Text(context.t('Approvals')),
          ),
          OutlinedButton.icon(
            onPressed: () => context.go('/purchase-invoices'),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: Text(context.t('Invoices')),
          ),
          OutlinedButton.icon(
            onPressed: () => context.push('/purchase-monitoring'),
            icon: const Icon(Icons.analytics_outlined, size: 18),
            label: Text(context.t('Monitoring')),
          ),
        ],
      ),
      if (total > 0) ...[
        const SizedBox(height: 16),
        SectionCard(
          title: 'Invoice health',
          children: [
            InfoRow('Total invoices', '$total'),
            for (final (:label, :count) in dashboard.health)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InfoRow(label, '$count'),
                    LinearProgressIndicator(
                      value: count / total,
                      minHeight: 6,
                      color: colors[label],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
      if (dashboard.queue.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          context.t('Approval queue'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        for (final row in dashboard.queue)
          InvoiceRowCard(
            row: row,
            onTap: () async {
              await context.push('/purchase-sales/${row.id}');
              if (context.mounted) ref.invalidate(purchaseDashboardProvider);
            },
          ),
      ],
      const SizedBox(height: 8),
      _Alerts(),
    ];
  }
}

class _Alerts extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(purchaseMonitoringProvider)
        .when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(context.t(errorMessage(error))),
              TextButton(
                onPressed: () => ref.invalidate(purchaseMonitoringProvider),
                child: Text(context.t('Retry')),
              ),
            ],
          ),
          data: (monitoring) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final alert in monitoring.alerts) AlertCard(alert)],
          ),
        );
  }
}
