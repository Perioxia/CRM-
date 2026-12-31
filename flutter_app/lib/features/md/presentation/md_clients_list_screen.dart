import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class MdClientsListScreen extends ConsumerStatefulWidget {
  const MdClientsListScreen({super.key});

  @override
  ConsumerState<MdClientsListScreen> createState() =>
      _MdClientsListScreenState();
}

class _MdClientsListScreenState extends ConsumerState<MdClientsListScreen> {
  String _search = '';
  late final _clients = PagedListController<MdClient>(
    (skip, limit) => ref
        .read(mdRepositoryProvider)
        .clients(skip: skip, limit: limit, search: _search),
  );

  @override
  void dispose() {
    _clients.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/clients/$id');
    if (mounted) await _clients.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Company Clients'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SearchField(
              hint: 'Search clients',
              onChanged: (value) {
                _search = value;
                _clients.reload();
              },
            ),
          ),
          ListenableBuilder(
            listenable: _clients,
            builder: (context, _) => _clients.total == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Muted(
                      context.t('Total: {count}', {'count': _clients.total}),
                    ),
                  ),
          ),
          Expanded(
            child: PagedListView<MdClient>(
              controller: _clients,
              emptyTitle: 'No clients found',
              emptyIcon: Icons.business_outlined,
              itemBuilder: (context, client) => AdminCard(
                onTap: () => _open(client.id),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: context.desk.accentSubtle,
                      foregroundColor: context.desk.accent,
                      child: Text(initialOf(client.name)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            client.name,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (client.company?.isNotEmpty ?? false)
                            Muted(client.company!),
                          if (client.owner != null) Muted(client.owner!),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
