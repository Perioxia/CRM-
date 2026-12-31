import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/invoice_form_screen.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class PurchaseInvoicesScreen extends ConsumerStatefulWidget {
  const PurchaseInvoicesScreen({
    super.key,
    this.initialStatusFilter,
    this.initialSearch = '',
  });

  /// From a `?search=` link.
  final String initialSearch;

  /// From navigation `extra`, e.g. a KPI tap on the dashboard.
  final String? initialStatusFilter;

  @override
  ConsumerState<PurchaseInvoicesScreen> createState() =>
      _PurchaseInvoicesScreenState();
}

class _PurchaseInvoicesScreenState
    extends ConsumerState<PurchaseInvoicesScreen> {
  late String? _status = widget.initialStatusFilter;
  late String _search = widget.initialSearch;
  InvoiceSummary? _summary;

  late final _controller = PagedListController<InvoiceRow>((skip, limit) async {
    final repository = ref.read(purchaseRepositoryProvider);
    final status = _status;
    Future<PurchaseInvoicePage> load(int skip, int limit) async {
      final page = await repository.invoices(
        skip: skip,
        limit: limit,
        status: status,
      );
      if (mounted) setState(() => _summary = page.summary);
      return page;
    }

    if (_search.isEmpty) {
      final page = await load(skip, limit);
      return (items: page.items, total: page.total);
    }
    return searchRows((skip, limit) async {
      final page = await load(skip, limit);
      return (items: page.items, total: page.total);
    }, _search);
  });

  @override
  void didUpdateWidget(PurchaseInvoicesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatusFilter != oldWidget.initialStatusFilter ||
        widget.initialSearch != oldWidget.initialSearch) {
      _status = widget.initialStatusFilter;
      _search = widget.initialSearch;
      _controller.reload();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/purchase-invoice/$id');
    if (mounted) await _controller.refresh();
  }

  Future<void> _create() async {
    final id = await InvoiceFormScreen.open(context, purchase: true);
    if (id != null && mounted) await _open(id);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => setState(() => _summary = null));
    final summary = _summary;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Invoice Management'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.note_add_outlined),
        label: Text(context.t('New invoice')),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              key: ValueKey(widget.initialSearch),
              initialValue: widget.initialSearch,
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
          if (summary != null)
            StatStrip([
              (
                'Total Volume',
                '${summary.paid + summary.pending + summary.overdue + summary.draft}',
                null,
              ),
              ('Paid', '${summary.paid}', context.desk.success),
              ('Pending', '${summary.pending}', context.desk.warning),
              (
                'Overdue',
                '${summary.overdue}',
                summary.overdue > 0 ? context.desk.error : null,
              ),
              ('Draft', '${summary.draft}', null),
              ('Outstanding', formatInr(summary.outstanding), null),
            ]),
          Expanded(
            child: PagedListView<InvoiceRow>(
              controller: _controller,
              emptyTitle: 'No invoices',
              emptyIcon: Icons.receipt_long_outlined,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemBuilder: (context, row) => InvoiceRowCard(
                row: row,
                note: switch (row.status) {
                  'Paid' => context.t('Payment: Settled'),
                  'Draft' => null,
                  _ => context.t('Payment: Awaiting'),
                },
                onTap: () => _open(row.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
