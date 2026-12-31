import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// `company_status_changed:suspended` -> `Company status changed: suspended`.
String _words(String action) =>
    statusLabel(action.replaceAll('_', ' ').replaceFirst(':', ': '));

class CrmPlatformLogsScreen extends ConsumerStatefulWidget {
  const CrmPlatformLogsScreen({super.key});

  @override
  ConsumerState<CrmPlatformLogsScreen> createState() =>
      _CrmPlatformLogsScreenState();
}

class _CrmPlatformLogsScreenState extends ConsumerState<CrmPlatformLogsScreen> {
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final provider = crmPlatformLogsProvider(_days);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Audit Logs')),
        actions: [
          PopupMenuButton<int>(
            tooltip: context.t('Period'),
            icon: const Icon(Icons.date_range_outlined),
            initialValue: _days,
            onSelected: (days) => setState(() => _days = days),
            itemBuilder: (_) => [
              for (final days in const [7, 14, 30, 90, 365])
                PopupMenuItem(
                  value: days,
                  child: Text(context.t('Last {days} days', {'days': days})),
                ),
            ],
          ),
        ],
      ),
      body: PlatformBody(
        child: AsyncView<({List<PlatformLog> logs, int total})>(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          isEmpty: (page) => page.logs.isEmpty,
          emptyTitle: 'No entries in this period',
          emptyIcon: Icons.list_alt_outlined,
          data: (page) => RefreshIndicator(
            onRefresh: () => ref.refresh(provider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Muted(
                  context.t('Showing {shown} of {total}', {
                    'shown': page.logs.length,
                    'total': page.total,
                  }),
                ),
                const SizedBox(height: 8),
                for (final log in page.logs)
                  AdminCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _words(log.action),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Muted(
                          [
                            ?log.performedBy,
                            if (log.companyId != null)
                              context.t('Company #{id}', {'id': log.companyId}),
                          ].join(' · '),
                        ),
                        Muted(formatDateTime(log.time)),
                        Muted(
                          context.t('IP address: {ip}', {
                            'ip': log.ipAddress ?? context.t('N/A'),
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
