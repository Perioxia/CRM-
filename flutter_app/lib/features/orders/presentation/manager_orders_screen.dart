import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// Invoices raised by the active team (`/api/manager/invoices`).
class ManagerOrdersScreen extends ConsumerStatefulWidget {
  const ManagerOrdersScreen({super.key});

  @override
  ConsumerState<ManagerOrdersScreen> createState() =>
      _ManagerOrdersScreenState();
}

class _ManagerOrdersScreenState extends ConsumerState<ManagerOrdersScreen> {
  String? _status;
  String _search = '';

  late final _controller = PagedListController<InvoiceRow>((skip, limit) {
    final repository = ref.read(invoiceRepositoryProvider);
    final status = _status;
    Future<CatalogPage<InvoiceRow>> load(int skip, int limit) =>
        repository.teamInvoices(skip: skip, limit: limit, status: status);
    return _search.isEmpty ? load(skip, limit) : searchRows(load, _search);
  });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/invoices/$id');
    if (mounted) await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Team orders'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              hint: 'Search client, number or rep',
              onChanged: (value) {
                _search = value;
                _controller.reload();
              },
            ),
          ),
          FilterChips<String?>(
            options: [
              (null, 'All'),
              for (final status in invoiceStatuses) (status, status),
            ],
            selected: _status,
            onSelected: (status) {
              setState(() => _status = status);
              _controller.reload();
            },
          ),
          Expanded(
            child: PagedListView<InvoiceRow>(
              controller: _controller,
              emptyTitle: 'No team invoices',
              emptyIcon: Icons.receipt_long_outlined,
              itemBuilder: (context, row) =>
                  InvoiceRowCard(row: row, onTap: () => _open(row.id)),
            ),
          ),
        ],
      ),
    );
  }
}
