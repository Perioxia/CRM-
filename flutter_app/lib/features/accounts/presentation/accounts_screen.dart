import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/account.dart';
import 'package:perioxia_crm/features/accounts/presentation/account_form_page.dart';
import 'package:perioxia_crm/features/accounts/providers/accounts_providers.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class AccountsScreen extends ConsumerStatefulWidget {
  const AccountsScreen({super.key});

  @override
  ConsumerState<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends ConsumerState<AccountsScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final provider = accountListProvider(_search);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Accounts'))),
      floatingActionButton: FloatingActionButton(
        tooltip: context.t('Add account'),
        onPressed: () => openPage<void>(context, const AccountFormPage()),
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: SearchField(
              hint: 'Search accounts',
              onChanged: (value) => setState(() => _search = value),
            ),
          ),
          Expanded(
            child: AsyncView<List<Account>>(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              isEmpty: (accounts) => accounts.isEmpty,
              emptyTitle: _search.isEmpty
                  ? 'No accounts yet'
                  : 'No accounts match',
              emptyIcon: Icons.apartment_outlined,
              data: (accounts) => RefreshIndicator(
                onRefresh: () => ref.refresh(provider.future),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                  itemCount: accounts.length,
                  itemBuilder: (context, index) {
                    final account = accounts[index];
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.apartment_outlined),
                        title: Text(account.name),
                        subtitle: Text(
                          context.t(
                            account.contactCount == 1
                                ? '{count} contact'
                                : '{count} contacts',
                            {'count': account.contactCount},
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/accounts/${account.id}'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
