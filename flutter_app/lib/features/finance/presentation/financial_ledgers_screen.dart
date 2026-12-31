import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

final _ledgersProvider = FutureProvider.autoDispose<List<LedgerInfo>>(
  (ref) => ref.watch(ledgerRepositoryProvider).ledgers(),
);

class FinancialLedgersScreen extends ConsumerWidget {
  const FinancialLedgersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Financial Ledgers'))),
      body: AsyncView<List<LedgerInfo>>(
        value: ref.watch(_ledgersProvider),
        onRetry: () => ref.invalidate(_ledgersProvider),
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No ledgers available for your role.',
        data: (list) => RefreshIndicator(
          onRefresh: () => settleRefresh(ref.refresh(_ledgersProvider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              for (final ledger in list)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(context.t(ledger.name)),
                    subtitle: Text(
                      context.t(ledger.canEdit ? 'View and edit' : 'View only'),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.push('/finance-ledgers/${ledger.slug}'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
