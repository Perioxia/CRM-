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

typedef _SalesCounts = ({int all, int draft, int approved, int rejected});

final _salesCountsProvider = FutureProvider.autoDispose<_SalesCounts>((
  ref,
) async {
  final repository = ref.watch(purchaseRepositoryProvider);
  final pages = await Future.wait([
    repository.sales(skip: 0, limit: 1),
    repository.sales(skip: 0, limit: 1, status: 'Draft'),
    repository.sales(skip: 0, limit: 1, status: 'Pending'),
    repository.sales(skip: 0, limit: 1, status: 'Cancelled'),
  ]);
  return (
    all: pages[0].total ?? 0,
    draft: pages[1].total ?? 0,
    approved: pages[2].total ?? 0,
    rejected: pages[3].total ?? 0,
  );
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
    ref.invalidate(_salesCountsProvider);
    await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final countsAsync = ref.watch(_salesCountsProvider);
    final counts = countsAsync.value;
    final options = <(String?, String, int?)>[
      (null, 'All', counts?.all),
      ('Draft', 'Pending review', counts?.draft),
      ('Pending', 'Approved', counts?.approved),
      ('Cancelled', 'Rejected', counts?.rejected),
    ];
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
          countsAsync.when(
            data: (c) => c.draft == 0
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                    child: Text(
                      context.t('{count} pending review', {'count': c.draft}),
                      style: TextStyle(color: context.desk.warning),
                    ),
                  ),
            loading: () => const SizedBox.shrink(),
            error: (_, _) => TextButton(
              onPressed: () => ref.invalidate(_salesCountsProvider),
              child: Text(context.t('Could not load the totals. Retry')),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                for (final (value, label, count) in options)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        count == null
                            ? context.t(label)
                            : '${context.t(label)} ($count)',
                      ),
                      selected: value == _status,
                      onSelected: (_) {
                        setState(() => _status = value);
                        _controller.reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<InvoiceRow>(
              controller: _controller,
              onRefresh: () => ref.invalidate(_salesCountsProvider),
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
