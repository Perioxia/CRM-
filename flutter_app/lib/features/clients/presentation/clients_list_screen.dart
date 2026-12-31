import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/data/repositories/client_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/imports/presentation/csv_import_screen.dart';
import 'package:perioxia_crm/features/imports/presentation/import_menu.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class ClientsListScreen extends ConsumerStatefulWidget {
  const ClientsListScreen({super.key});

  @override
  ConsumerState<ClientsListScreen> createState() => _ClientsListScreenState();
}

class _ClientsListScreenState extends ConsumerState<ClientsListScreen> {
  late final _clients = PagedListController<Client>(
    (skip, limit) => ref
        .read(clientRepositoryProvider)
        .getClientPage(skip: skip, limit: limit, search: _search),
    pageSize: 50,
  );
  String _search = '';

  @override
  void dispose() {
    _clients.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.t('Clients')),
      actions: [
        ImportMenuButton(kind: ImportKind.clients, onChanged: _clients.refresh),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SearchField(
            hint: 'Search clients...',
            onChanged: (value) {
              _search = value;
              _clients.reload();
            },
          ),
        ),
        ListTotal(list: _clients, label: 'Clients'),
        Expanded(
          child: PagedListView<Client>(
            controller: _clients,
            emptyTitle: 'No clients yet',
            emptyIcon: Icons.business_outlined,
            itemBuilder: (context, client) => RecordCard(
              onTap: () => context.push('/clients/${client.id}'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          client.name,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusBadge(label: 'Active', color: context.desk.success),
                    ],
                  ),
                  if (client.organisation != null)
                    MutedText(client.organisation!),
                  if (client.email != null && client.email!.isNotEmpty)
                    MutedText(client.email!),
                  if (client.createdAt != null)
                    MutedText(
                      context.t('Since {date}', {
                        'date': formatDate(client.createdAt),
                      }),
                    ),
                  if (client.assignedToName != null)
                    MutedText(
                      '${context.t('Owner')}: ${client.assignedToName}',
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
