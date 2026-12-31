import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/purchase/presentation/metric_grid.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class PurchaseMonitoringScreen extends ConsumerWidget {
  const PurchaseMonitoringScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Purchase Monitoring')),
        actions: [
          if (canAccess('/purchase-invoices', role))
            IconButton(
              tooltip: context.t('Invoices'),
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => context.push('/purchase-invoices'),
            ),
        ],
      ),
      body: AsyncView<PurchaseMonitoring>(
        value: ref.watch(purchaseMonitoringProvider),
        onRetry: () => ref.invalidate(purchaseMonitoringProvider),
        data: (data) => RefreshIndicator(
          onRefresh: () =>
              settleRefresh(ref.refresh(purchaseMonitoringProvider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _SignalSummary(data),
              MetricGrid([
                Metric('Pending', '${data.pendingInvoices}'),
                Metric('Overdue', '${data.overdueInvoices}'),
                Metric('Overdue amount', formatInr(data.overdueAmount)),
                Metric(
                  'Pending amount',
                  formatInr(data.pendingAmount),
                  onTap: _toInvoices(context, role),
                ),
                Metric('Paid amount', formatInr(data.paidAmount)),
                Metric(
                  'Settlement rate',
                  '${formatQuantity(data.settlementRate)}%',
                  onTap: _toInvoices(context, role),
                ),
                Metric('Total invoices', '${data.totalInvoices}'),
              ]),
              const SizedBox(height: 12),
              if (data.riskTrend.isNotEmpty) _Trend(data.riskTrend),
              Text(
                context.t('Alerts'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (data.alerts.isEmpty) Text(context.t('No alerts')),
              for (final alert in data.alerts) AlertCard(alert),
            ],
          ),
        ),
      ),
    );
  }
}

/// Operational figures lead to the invoices, for those who may open them.
VoidCallback? _toInvoices(BuildContext context, AppRole? role) =>
    canAccess('/purchase-invoices', role)
    ? () => context.push('/purchase-invoices')
    : null;

class _SignalSummary extends StatelessWidget {
  const _SignalSummary(this.data);

  final PurchaseMonitoring data;

  @override
  Widget build(BuildContext context) {
    int count(String severity) =>
        data.alerts.where((alert) => alert.severity == severity).length;
    final trend = switch (data.trend) {
      'improving' => 'Improving',
      'worsening' => 'Worsening',
      _ => 'Stable',
    };
    final rate = '${formatQuantity(data.settlementRate)}%';
    return SectionCard(
      title: 'Purchase Signal Summary',
      children: [
        InfoRow('Active signals', '${data.alerts.length}'),
        InfoRow('Critical', '${count('High')}'),
        InfoRow('Warning', '${count('Medium')}'),
        InfoRow('Low', '${count('Low')}'),
        InfoRow('Trend', context.t(trend)),
        const SizedBox(height: 4),
        Text(
          data.overdueInvoices > 0
              ? context.t(
                  '{count} overdue invoices require attention. Settlement rate: {rate}',
                  {'count': data.overdueInvoices, 'rate': rate},
                )
              : context.t('All invoices on track. Settlement rate: {rate}', {
                  'rate': rate,
                }),
          style: TextStyle(color: context.desk.textSecondary),
        ),
      ],
    );
  }
}

/// Invoices created on each of the last seven days.
class _Trend extends StatelessWidget {
  const _Trend(this.points);

  final List<({String day, int value})> points;

  @override
  Widget build(BuildContext context) {
    final highest = points.fold(1, (max, p) => p.value > max ? p.value : max);
    return SectionCard(
      title: 'Activity (7 days)',
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final point in points)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Column(
                    children: [
                      Text('${point.value}'),
                      Container(
                        height: 4 + 60 * point.value / highest,
                        color: context.desk.accent.withValues(alpha: 0.4),
                      ),
                      FittedBox(child: Text(context.t(point.day))),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
