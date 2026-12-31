import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/purchase/providers/purchase_providers.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// The web's review buckets. A draft is waiting for purchase.
String reviewState(String status) => switch (status) {
  'Draft' => 'Pending review',
  'Pending' || 'Paid' || 'Overdue' => 'Approved',
  'Cancelled' => 'Rejected',
  _ => status,
};

class PurchaseSalesListScreen extends ConsumerStatefulWidget {
  const PurchaseSalesListScreen({super.key});

  @override
  ConsumerState<PurchaseSalesListScreen> createState() =>
      _PurchaseSalesListScreenState();
}

class _PurchaseSalesListScreenState
    extends ConsumerState<PurchaseSalesListScreen> {
  String? _status;
  String _search = '';

  late final _controller = PagedListController<InvoiceRow>((skip, limit) {
    final repository = ref.read(purchaseRepositoryProvider);
    final status = _status;
    if (_search.isEmpty) {
      return repository.sales(skip: skip, limit: limit, status: status);
    }
    return searchRows(
      (skip, limit) =>
          repository.sales(skip: skip, limit: limit, status: status),
      _search,
    );
  });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/purchase-sales/$id');
    if (mounted) await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Sales approvals'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              hint: 'Search client or amount',
              onChanged: (value) {
                _search = value;
                _controller.reload();
              },
            ),
          ),
          FilterChips<String?>(
            options: const [
              (null, 'All'),
              ('Draft', 'Pending review'),
              ('Pending', 'Approved'),
              ('Cancelled', 'Rejected'),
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
              emptyTitle: 'Nothing to review',
              emptyIcon: Icons.fact_check_outlined,
              itemBuilder: (context, row) => InvoiceRowCard(
                row: row,
                status: reviewState(row.status!),
                onTap: () => _open(row.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
