import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

int _share(int count, int total) =>
    total == 0 ? 0 : (count * 100 / total).round();

String _clock(DateTime time) {
  final h = time.hour.toString().padLeft(2, '0');
  final m = time.minute.toString().padLeft(2, '0');
  return '$h:$m';
}

int _countOf(List<(String, int)> counts, String label) =>
    counts.where((entry) => entry.$1 == label).firstOrNull?.$2 ?? 0;

class CrmPlatformDashboardScreen extends ConsumerStatefulWidget {
  const CrmPlatformDashboardScreen({super.key});

  @override
  ConsumerState<CrmPlatformDashboardScreen> createState() =>
      _CrmPlatformDashboardScreenState();
}

class _CrmPlatformDashboardScreenState
    extends ConsumerState<CrmPlatformDashboardScreen> {
  DateTime _updatedAt = DateTime.now();

  Future<void> _refresh() async {
    final _ = await ref.refresh(crmPlatformMetricsProvider.future);
    if (mounted) setState(() => _updatedAt = DateTime.now());
  }

  void _reload() {
    ref.invalidate(crmPlatformMetricsProvider);
    setState(() => _updatedAt = DateTime.now());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(context.t('Perioxia platform')),
            Text(
              context.t('Updated {time}', {'time': _clock(_updatedAt)}),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: context.desk.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: context.t('Refresh'),
            icon: const Icon(Icons.refresh),
            onPressed: _reload,
          ),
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
          onRetry: _reload,
          data: (metrics) => RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                SectionTitle(context.t('Companies')),
                _companyKpis(context, metrics.companies),
                const SizedBox(height: 12),
                _companyStatusBar(context, metrics.companies),
                for (final (title, counts) in [
                  ('Users', metrics.users),
                  ('All companies together', metrics.business),
                ]) ...[
                  SectionTitle(context.t(title)),
                  StatGrid([
                    for (final (label, count) in counts)
                      (context.t(label), '$count'),
                  ]),
                ],
                _planDistribution(context, metrics.plans),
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

  Widget _companyKpis(BuildContext context, List<(String, int)> counts) {
    final total = _countOf(counts, 'Total');
    final active = _countOf(counts, 'Active');
    final pending = _countOf(counts, 'Pending');
    final suspended = _countOf(counts, 'Suspended');
    final suspendedPct = _share(suspended, total);
    return KpiGrid([
      Kpi(context.t('Total'), '$total'),
      Kpi(context.t('Active'), '$active', color: context.desk.success),
      Kpi(
        context.t('Pending approvals'),
        '$pending',
        color: pending > 0 ? context.desk.warning : context.desk.textMuted,
        sub: pending == 0 ? context.t('Queue is clear') : null,
        onTap: () => context.go('/platform-pending'),
      ),
      Kpi(
        context.t('Suspended'),
        '$suspended',
        color: suspended > 0 ? context.desk.error : null,
        sub: context.t('{percent}% of companies', {'percent': suspendedPct}),
        onTap: () => context.go('/platform-companies'),
      ),
    ]);
  }

  Widget _companyStatusBar(BuildContext context, List<(String, int)> counts) {
    final segments = [
      ('Active', _countOf(counts, 'Active'), context.desk.success),
      ('Pending', _countOf(counts, 'Pending'), context.desk.warning),
      ('Suspended', _countOf(counts, 'Suspended'), context.desk.error),
    ];
    final sum = segments.fold<int>(0, (acc, s) => acc + s.$2);
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Company status'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: SizedBox(
              height: 10,
              child: sum == 0
                  ? ColoredBox(color: context.desk.border)
                  : Row(
                      children: [
                        for (final (_, count, color) in segments)
                          if (count > 0)
                            Flexible(
                              flex: count,
                              child: ColoredBox(
                                color: color,
                                child: const SizedBox.expand(),
                              ),
                            ),
                      ],
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              for (final (label, count, color) in segments)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${context.t(label)} · $count (${_share(count, sum)}%)',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.desk.textSecondary,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _planDistribution(
    BuildContext context,
    List<({int planId, int count})> plans,
  ) {
    final total = plans.fold<int>(0, (sum, plan) => sum + plan.count);
    return Panel(
      title: context.t('Plan distribution'),
      link: context.t('View plans'),
      onLink: () => context.go('/platform-plans'),
      children: [
        for (final plan in plans) ...[
          Row(
            children: [
              Expanded(child: Text(planName(plan.planId))),
              Text(
                '${plan.count} · ${_share(plan.count, total)}%',
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : plan.count / total,
              minHeight: 6,
              color: context.desk.accent,
              backgroundColor: context.desk.border,
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
