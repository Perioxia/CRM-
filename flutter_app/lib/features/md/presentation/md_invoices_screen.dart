import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class MdInvoicesScreen extends ConsumerStatefulWidget {
  const MdInvoicesScreen({super.key});

  @override
  ConsumerState<MdInvoicesScreen> createState() => _MdInvoicesScreenState();
}

class _MdInvoicesScreenState extends ConsumerState<MdInvoicesScreen> {
  String? _status;
  late final _invoices = PagedListController<MdInvoice>(
    (skip, limit) => ref
        .read(mdRepositoryProvider)
        .invoices(skip: skip, limit: limit, status: _status),
  );

  @override
  void dispose() {
    _invoices.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Invoices'))),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                for (final status in const [
                  null,
                  'Draft',
                  'Pending',
                  'Paid',
                  'Overdue',
                  'Cancelled',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(context.t(status ?? 'All')),
                      selected: _status == status,
                      onSelected: (_) {
                        setState(() => _status = status);
                        _invoices.reload();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<MdInvoice>(
              controller: _invoices,
              emptyTitle: 'No invoices',
              emptyIcon: Icons.receipt_long_outlined,
              itemBuilder: (context, invoice) => AdminCard(
                onTap: () => context.push('/invoices/${invoice.id}'),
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
                        context.t('Due {date}', {
                          'date': formatDate(invoice.dueDate),
                        }),
                      ].join(' · '),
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
}
