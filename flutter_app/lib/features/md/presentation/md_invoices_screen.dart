import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/all_rows.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// Every invoice: the server cannot search this list or count it by status.
final _mdInvoicesProvider = FutureProvider.autoDispose<List<MdInvoice>>((ref) {
  final repository = ref.watch(mdRepositoryProvider);
  return allRows(
    (skip, limit) => repository.invoices(skip: skip, limit: limit),
  );
});

class MdInvoicesScreen extends ConsumerStatefulWidget {
  const MdInvoicesScreen({super.key, this.initialSearch});

  final String? initialSearch;

  @override
  ConsumerState<MdInvoicesScreen> createState() => _MdInvoicesScreenState();
}

class _MdInvoicesScreenState extends ConsumerState<MdInvoicesScreen> {
  String? _status;
  late String _search = widget.initialSearch ?? '';

  List<MdInvoice> _matching(List<MdInvoice> all) {
    final needle = _search.toLowerCase();
    return all
        .where(
          (invoice) =>
              (_status == null || invoice.status == _status) &&
              (invoice.client.toLowerCase().contains(needle) ||
                  invoice.number.toLowerCase().contains(needle)),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Invoices'))),
      body: AsyncView<List<MdInvoice>>(
        value: ref.watch(_mdInvoicesProvider),
        onRetry: () => ref.invalidate(_mdInvoicesProvider),
        isEmpty: (all) => all.isEmpty,
        emptyTitle: 'No invoices',
        emptyIcon: Icons.receipt_long_outlined,
        data: _body,
      ),
    );
  }

  Widget _body(List<MdInvoice> all) {
    int count(Set<String> statuses) =>
        all.where((invoice) => statuses.contains(invoice.status)).length;
    final overdue = count({'Overdue'});
    final rows = _matching(all);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: SearchField(
            hint: 'Search by client or number',
            initialValue: _search,
            onChanged: (value) => setState(() => _search = value),
          ),
        ),
        StatStrip([
          ('Total Volume', '${all.length}', null),
          ('Paid', '${count({'Paid'})}', context.desk.success),
          ('Pending', '${count({'Pending', 'Sent'})}', context.desk.warning),
          ('Overdue', '$overdue', overdue > 0 ? context.desk.error : null),
        ]),
        FilterChips<String?>(
          options: [
            (null, 'All'),
            for (final status in const [
              'Draft',
              'Pending',
              'Paid',
              'Overdue',
              'Cancelled',
            ])
              (status, status),
          ],
          selected: _status,
          onSelected: (status) => setState(() => _status = status),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () =>
                settleRefresh(ref.refresh(_mdInvoicesProvider.future)),
            child: rows.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      EmptyState(
                        icon: Icons.search_off,
                        title: context.t('No matching records found'),
                      ),
                    ],
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: rows.length,
                    itemBuilder: (context, index) => _card(rows[index]),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _card(MdInvoice invoice) {
    return AdminCard(
      onTap: () async {
        await context.push('/invoices/${invoice.id}');
        if (mounted) ref.invalidate(_mdInvoicesProvider);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                invoice.number,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              StatusBadge(label: invoice.status),
            ],
          ),
          Text(invoice.client),
          Text(
            rupeeText(invoice.amount),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Muted(
            [
              invoice.salesRep,
              context.t(invoice.paymentStatus),
              context.t('Due {date}', {'date': formatDate(invoice.dueDate)}),
            ].join(' · '),
          ),
        ],
      ),
    );
  }
}
