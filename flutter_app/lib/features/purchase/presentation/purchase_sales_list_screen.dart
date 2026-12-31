import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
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

final _pendingCountProvider = FutureProvider.autoDispose<int>((ref) async {
  final page = await ref
      .watch(purchaseRepositoryProvider)
      .sales(skip: 0, limit: 1, status: 'Draft');
  return page.total!;
});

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
      sale: true,
    );
  });

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/purchase-sales/$id');
    if (!mounted) return;
    ref.invalidate(_pendingCountProvider);
    await _controller.refresh();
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
          ref
              .watch(_pendingCountProvider)
              .when(
                data: (count) => count == 0
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Text(
                          context.t('{count} pending review', {'count': count}),
                          style: TextStyle(color: context.desk.warning),
                        ),
                      ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => TextButton(
                  onPressed: () => ref.invalidate(_pendingCountProvider),
                  child: Text(context.t('Could not load the totals. Retry')),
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
              onRefresh: () => ref.invalidate(_pendingCountProvider),
              emptyTitle: 'Nothing to review',
              emptyIcon: Icons.fact_check_outlined,
              itemBuilder: (context, row) => InvoiceRowCard(
                row: row,
                status: reviewState(row.status!),
                note: [
                  'SAL-${row.id}',
                  if (row.status != 'Draft') context.t('Verified'),
                ].join(' · '),
                onTap: () => _open(row.id),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
