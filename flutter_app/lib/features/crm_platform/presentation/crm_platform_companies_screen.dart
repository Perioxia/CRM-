import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/data/repositories/crm_platform_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// Server omits pending companies when `status` is unset, so Pending uses its
/// own filtered query.
final _pendingCompaniesFilterProvider =
    FutureProvider.autoDispose<List<PlatformCompany>>(
      (ref) =>
          ref.watch(crmPlatformRepositoryProvider).companies(status: 'pending'),
    );

class CrmPlatformCompaniesScreen extends ConsumerStatefulWidget {
  const CrmPlatformCompaniesScreen({super.key});

  @override
  ConsumerState<CrmPlatformCompaniesScreen> createState() =>
      _CrmPlatformCompaniesScreenState();
}

class _CrmPlatformCompaniesScreenState
    extends ConsumerState<CrmPlatformCompaniesScreen> {
  String? _status;
  String _search = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Companies'))),
      body: PlatformBody(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SearchField(
                hint: 'Search companies',
                onChanged: (value) =>
                    setState(() => _search = value.toLowerCase()),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Row(
                children: [
                  for (final status in const [
                    null,
                    'active',
                    'trial',
                    'pending',
                    'suspended',
                    'rejected',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(context.t(statusLabel(status ?? 'all'))),
                        selected: _status == status,
                        onSelected: (_) => setState(() => _status = status),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(child: _list()),
          ],
        ),
      ),
    );
  }

  List<PlatformCompany> _matching(List<PlatformCompany> companies) => [
    for (final company in companies)
      if ((_status == null || company.status == _status) &&
          company.name.toLowerCase().contains(_search))
        company,
  ];

  Widget _list() {
    final provider = _status == 'pending'
        ? _pendingCompaniesFilterProvider
        : crmPlatformCompaniesProvider;
    return AsyncView<List<PlatformCompany>>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      isEmpty: (companies) => _matching(companies).isEmpty,
      emptyTitle: 'No companies found',
      emptyIcon: Icons.business_outlined,
      data: (companies) {
        final matching = _matching(companies);
        return RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: matching.length,
          itemBuilder: (context, index) {
            final company = matching[index];
            return AdminCard(
              onTap: () => context.push('/platform-companies/${company.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        company.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      StatusBadge(label: statusLabel(company.status)),
                    ],
                  ),
                  Muted(
                    [
                      planName(company.planId),
                      context.t('{count} users', {'count': company.userCount}),
                      formatDate(company.requestedAt),
                    ].join(' · '),
                  ),
                ],
              ),
            );
          },
        ),
      );
    },
  );
  }
}
