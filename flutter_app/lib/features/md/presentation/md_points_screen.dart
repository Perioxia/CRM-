import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

class MdPointsScreen extends ConsumerStatefulWidget {
  const MdPointsScreen({super.key});

  @override
  ConsumerState<MdPointsScreen> createState() => _MdPointsScreenState();
}

class _MdPointsScreenState extends ConsumerState<MdPointsScreen> {
  String _period = '30d';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final provider = mdPointsProvider(_period);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Points / Incentives'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Column(
              children: [
                SearchField(
                  hint: 'Search name or ID',
                  onChanged: (value) =>
                      setState(() => _search = value.toLowerCase()),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: _period,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.t('Period'),
                    isDense: true,
                  ),
                  items: [
                    for (final (value, label) in const [
                      ('30d', 'Last 30 Days'),
                      ('year', 'Last 365 Days'),
                      ('all', 'Lifetime'),
                    ])
                      DropdownMenuItem(
                        value: value,
                        child: Text(context.t(label)),
                      ),
                  ],
                  onChanged: (value) => setState(() => _period = value!),
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView<MdPoints>(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              isEmpty: (points) => points.people.isEmpty,
              emptyTitle: 'Nobody earns points yet',
              data: (points) {
                final people = [
                  for (final person in points.people)
                    if ('${person.name} ${person.code}'.toLowerCase().contains(
                      _search,
                    ))
                      person,
                ];
                return RefreshIndicator(
                  onRefresh: () => ref.refresh(provider.future),
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: people.length + 1,
                    itemBuilder: (context, index) => index == 0
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: StatGrid([
                              (
                                context.t('Total points'),
                                '${points.totalPoints}',
                              ),
                              (
                                context.t('Bonus pool'),
                                formatInr(points.totalBonus),
                              ),
                              (context.t('Top performer'), points.topPerformer),
                            ]),
                          )
                        : _row(context, people[index - 1]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, MdPointsRow person) => AdminCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(person.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        Muted('${person.code} · ${context.t(roleLabel(person.role))}'),
        Muted(context.t('Tier: {tier}', {'tier': context.t(person.tier)})),
        InfoRow(
          context.t('{points} points', {'points': person.points}),
          formatInr(person.bonus),
        ),
      ],
    ),
  );
}
