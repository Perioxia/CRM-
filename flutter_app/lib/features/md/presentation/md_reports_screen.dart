import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

class MdReportsScreen extends ConsumerStatefulWidget {
  const MdReportsScreen({super.key});

  @override
  ConsumerState<MdReportsScreen> createState() => _MdReportsScreenState();
}

class _MdReportsScreenState extends ConsumerState<MdReportsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  void _shift(int months) =>
      setState(() => _month = DateTime(_month.year, _month.month + months));

  @override
  Widget build(BuildContext context) {
    final provider = mdMonthlyPerformanceProvider(_month);
    final latest = DateTime(DateTime.now().year, DateTime.now().month);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Monthly performance'))),
      body: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: context.t('Previous month'),
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _shift(-1),
              ),
              Expanded(
                child: Text(
                  DateFormat('MMMM yyyy').format(_month),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: context.t('Next month'),
                icon: const Icon(Icons.chevron_right),
                onPressed: _month.isBefore(latest) ? () => _shift(1) : null,
              ),
            ],
          ),
          Expanded(
            child: AsyncView<List<MdLeader>>(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              isEmpty: (leaders) => leaders.isEmpty,
              emptyTitle: 'No sales performance for this month.',
              data: (leaders) => RefreshIndicator(
                onRefresh: () => ref.refresh(provider.future),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    for (final (index, person) in leaders.indexed)
                      AdminCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${index + 1}. ${person.name}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Muted(person.email),
                            Muted(
                              context.t(
                                '{leads} leads · {converted} converted',
                                {
                                  'leads': person.leads,
                                  'converted': person.converted,
                                },
                              ),
                            ),
                            InfoRow(
                              context.t('Win rate'),
                              '${person.conversionRate}%',
                            ),
                            InfoRow(
                              context.t('Paid revenue'),
                              formatInr(person.revenue),
                            ),
                          ],
                        ),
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
