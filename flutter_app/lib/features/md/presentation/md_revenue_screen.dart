import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class MdRevenueScreen extends ConsumerWidget {
  const MdRevenueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Revenue')),
        actions: [
          IconButton(
            tooltip: context.t('Invoices'),
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: () => context.push('/md-invoices'),
          ),
        ],
      ),
      body: AsyncView<MdRevenue>(
        value: ref.watch(mdRevenueProvider),
        onRetry: () => ref.invalidate(mdRevenueProvider),
        data: (revenue) => RefreshIndicator(
          onRefresh: () => ref.refresh(mdRevenueProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              StatGrid([
                for (final kpi in revenue.kpis)
                  (
                    [context.t(kpi.label), ?kpi.change].join(' · '),
                    rupeeText(kpi.value),
                  ),
              ]),
              const SizedBox(height: 12),
              Muted(revenue.insight),
              SectionTitle(context.t('Weekly summary')),
              for (final week in revenue.weeks)
                InfoRow(
                  week.period,
                  '${rupeeText(week.revenue)} (${week.delta})',
                ),
              SectionTitle(context.t('Overdue invoices')),
              if (revenue.risks.isEmpty)
                Muted(context.t('No invoice is overdue.')),
              for (final risk in revenue.risks)
                AdminCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        risk.signal,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Muted(
                        '${rupeeText(risk.metric)} · ${context.t('Due {date}', {'date': risk.detected})}',
                      ),
                      StatusBadge(label: risk.severity),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
