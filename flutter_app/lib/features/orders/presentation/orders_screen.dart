import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/all_rows.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_form_screen.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// Every row, because the headline figures cover all of them.
final _allOrdersProvider = FutureProvider.autoDispose
    .family<List<InvoiceRow>, int?>((ref, clientId) {
      final repository = ref.watch(invoiceRepositoryProvider);
      return allRows(
        (skip, limit) =>
            repository.invoices(skip: skip, limit: limit, clientId: clientId),
      );
    });

/// Sales orders and invoices the signed-in user may see (`/api/invoices`).
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({
    super.key,
    this.appBarTitle = 'My Orders',
    this.clientId,
    this.clientName,
  });

  /// English source string.
  final String appBarTitle;

  /// Only this client's orders, when opened from the client.
  final int? clientId;
  final String? clientName;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  String? _status;
  String _search = '';
  late int? _clientId = widget.clientId;

  late final _controller = PagedListController<InvoiceRow>(
    (skip, limit) => ref
        .read(invoiceRepositoryProvider)
        .invoices(
          skip: skip,
          limit: limit,
          status: _status,
          search: _search,
          clientId: _clientId,
        ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _reloadAll() async {
    ref.invalidate(_allOrdersProvider(_clientId));
    await _controller.refresh();
  }

  Future<void> _open(int id) async {
    await context.push('/invoices/$id');
    if (mounted) await _reloadAll();
  }

  Future<void> _create() async {
    final clientId = _clientId;
    final id = await InvoiceFormScreen.open(
      context,
      client: clientId == null || widget.clientName == null
          ? null
          : ClientOption(id: clientId, name: widget.clientName!),
    );
    if (id != null && mounted) await _open(id);
  }

  Widget _figures() {
    final rows = ref.watch(_allOrdersProvider(_clientId));
    return rows.when(
      loading: () => const LinearProgressIndicator(),
      error: (_, _) => TextButton.icon(
        onPressed: () => ref.invalidate(_allOrdersProvider(_clientId)),
        icon: const Icon(Icons.refresh),
        label: Text(context.t('Could not load the totals. Retry')),
      ),
      data: (rows) {
        int count(Set<String> statuses) =>
            rows.where((row) => statuses.contains(row.status)).length;
        final value = rows
            .where((row) => row.status != 'Cancelled')
            .fold<num>(0, (sum, row) => sum + (row.amount ?? 0));
        return StatStrip([
          ('Total value', formatInr(value), null),
          ('Total Sourced', '${rows.length}', null),
          ('Settled / Paid', '${count({'Paid'})}', context.desk.success),
          (
            'Pending Approval',
            '${count({'Sent', 'Pending'})}',
            context.desk.warning,
          ),
          ('Drafts', '${count({'Draft'})}', null),
        ]);
      },
    );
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
          if (_clientId != null)
            InputChip(
              label: Text(
                widget.clientName ??
                    context.t('Client #{id}', {'id': _clientId}),
                overflow: TextOverflow.ellipsis,
              ),
              deleteButtonTooltipMessage: context.t('Show all clients'),
              onDeleted: () {
                setState(() => _clientId = null);
                _controller.reload();
              },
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
          _figures(),
          Expanded(
            child: PagedListView<InvoiceRow>(
              controller: _controller,
              onRefresh: () => ref.invalidate(_allOrdersProvider(_clientId)),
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
