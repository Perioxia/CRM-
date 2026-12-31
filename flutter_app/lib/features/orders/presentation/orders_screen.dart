import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_form_screen.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// Sales orders and invoices the signed-in user may see (`/api/invoices`).
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, this.appBarTitle = 'My Orders'});

  /// English source string.
  final String appBarTitle;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  String? _status;
  String _search = '';

  late final _controller = PagedListController<InvoiceRow>(
    (skip, limit) => ref
        .read(invoiceRepositoryProvider)
        .invoices(skip: skip, limit: limit, status: _status, search: _search),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/invoices/$id');
    if (mounted) await _controller.refresh();
  }

  Future<void> _create() async {
    final id = await InvoiceFormScreen.open(context);
    if (id != null && mounted) await _open(id);
  }

  @override
  Widget build(BuildContext context) {
    // As on the web, only the sales role creates orders from this list.
    final canCreate = appRoleOf(ref.watch(authProvider).user) == AppRole.sales;

    return Scaffold(
      appBar: AppBar(title: Text(context.t(widget.appBarTitle))),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(context.t('Create Order')),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              hint: 'Search by client or number',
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
              emptyTitle: 'No orders found',
              emptyIcon: Icons.receipt_long_outlined,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemBuilder: (context, row) =>
                  InvoiceRowCard(row: row, onTap: () => _open(row.id)),
            ),
          ),
        ],
      ),
    );
  }
}
