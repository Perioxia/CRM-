import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/admin_md.dart';
import 'package:perioxia_crm/data/repositories/md_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/charts.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/md/providers/md_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class MdEmployeeDetailScreen extends ConsumerStatefulWidget {
  const MdEmployeeDetailScreen({super.key, required this.userId});

  final int userId;

  @override
  ConsumerState<MdEmployeeDetailScreen> createState() =>
      _MdEmployeeDetailScreenState();
}

class _MdEmployeeDetailScreenState
    extends ConsumerState<MdEmployeeDetailScreen> {
  String _trend = 'Sales';

  /// The web's two views; incentive picks out the conversion figures.
  bool _incentive = false;

  Future<void> _transfer(MdEmployee person) async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TransferSheet(person: person),
    );
    if (sent == true && mounted) {
      showNote(context, context.t('Transfer request sent to your admin'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = mdEmployeeDetailProvider(widget.userId);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Employee'))),
      body: AsyncView<MdEmployeeDetail>(
        value: ref.watch(provider),
        onRetry: () => ref.invalidate(provider),
        data: (detail) => RefreshIndicator(
          onRefresh: () => ref.refresh(provider.future),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: _content(detail),
          ),
        ),
      ),
    );
  }

  List<Widget> _content(MdEmployeeDetail detail) {
    final person = detail.employee;
    final highlight = _incentive ? context.desk.accent : null;
    final values = switch (_trend) {
      'Sales' => detail.leadTrend,
      'Conversion' => detail.conversionTrend,
      _ => detail.activityTrend,
    };
    final today = DateTime.now();
    return [
      Text(person.name, style: Theme.of(context).textTheme.headlineSmall),
      Muted(person.email),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: [
          for (final (value, label) in const [
            (false, 'Escalation'),
            (true, 'Incentive'),
          ])
            ChoiceChip(
              label: Text(context.t(label)),
              selected: _incentive == value,
              onSelected: (_) => setState(() => _incentive = value),
            ),
        ],
      ),
      const SizedBox(height: 8),
      InfoRow(context.t('Employee ID'), person.code),
      InfoRow(context.t('Role'), context.t(roleLabel(person.role))),
      InfoRow(context.t('Team'), person.team ?? '—'),
      InfoRow(context.t('Supervisor'), detail.reportingTo ?? '—'),
      InfoRow(context.t('Status'), context.t(statusLabel(person.status))),
      InfoRow(context.t('Phone'), detail.phone ?? '—'),
      SectionTitle(context.t('Performance')),
      KpiGrid([
        Kpi(context.t('Assigned leads'), '${detail.leads}'),
        Kpi(context.t('Converted'), '${detail.converted}'),
        Kpi(
          context.t('Conversion Rate'),
          '${detail.winRate}%',
          color: highlight,
        ),
        Kpi(context.t('Team Avg Leads'), '${detail.teamAverage}'),
      ]),
      Panel(
        title: context.t('7-Day Activity Trends'),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final name in const ['Sales', 'Conversion', 'Activity'])
                ChoiceChip(
                  label: Text(context.t(name)),
                  selected: _trend == name,
                  onSelected: (_) => setState(() => _trend = name),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TrendChart(
            labels: [
              for (var i = values.length - 1; i >= 0; i--)
                DateFormat('d/M').format(today.subtract(Duration(days: i))),
            ],
            series: [
              ChartSeries(context.t(_trend), values, context.desk.accent),
            ],
          ),
        ],
      ),
      if (person.team != null)
        Panel(
          title: context.t('Team Benchmark Comparison'),
          children: [
            InfoRow(context.t('Team leads'), '${detail.teamLeads}'),
            InfoRow(context.t('Team conversions'), '${detail.teamConverted}'),
            InfoRow(
              context.t('Avg Conversions/Member'),
              detail.avgConvertedPerMember == null
                  ? '—'
                  : '${detail.avgConvertedPerMember}',
            ),
            _benchmark(
              'Leads against the team average',
              detail.leads,
              detail.teamAverage,
            ),
            _benchmark(
              'Conversion rate against the team',
              detail.winRate,
              detail.teamWinRate,
              suffix: '%',
            ),
          ],
        ),
      if (person.role == 'sales' || person.role == 'manager') ...[
        const SizedBox(height: 20),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: () => _transfer(person),
          icon: const Icon(Icons.swap_horiz),
          label: Text(context.t('Request transfer')),
        ),
      ],
    ];
  }

  Widget _benchmark(String label, num own, num team, {String suffix = ''}) {
    final difference = (own - team).round();
    return InfoRow(
      context.t(label),
      '$own$suffix / $team$suffix (${difference > 0 ? '+' : ''}$difference$suffix)',
    );
  }
}

class _TransferSheet extends ConsumerStatefulWidget {
  const _TransferSheet({required this.person});

  final MdEmployee person;

  @override
  ConsumerState<_TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends ConsumerState<_TransferSheet> {
  final _reason = TextEditingController();
  int? _teamId;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.t('Transfer {name}', {'name': widget.person.name}),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          ref
              .watch(mdTeamsProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, _) => TextButton(
                  onPressed: () => ref.invalidate(mdTeamsProvider),
                  child: Text(context.t('Could not load teams. Tap to retry.')),
                ),
                data: (teams) => DropdownButtonFormField<int>(
                  initialValue: _teamId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.t('Target team'),
                  ),
                  items: [
                    for (final team in teams)
                      if (team.name != widget.person.team)
                        DropdownMenuItem(
                          value: team.id,
                          child: Text(team.name),
                        ),
                  ],
                  onChanged: (value) => setState(() => _teamId = value),
                ),
              ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: context.t('Reason (optional)'),
            ),
          ),
          const SizedBox(height: 16),
          WriteBuilder(
            builder: (context, run) => FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: run == null || _teamId == null
                  ? null
                  : () => run(
                      () => ref
                          .read(mdRepositoryProvider)
                          .requestTransfer(
                            userId: widget.person.id,
                            targetTeamId: _teamId!,
                            reason: _reason.text.trim(),
                          ),
                      onSuccess: () => Navigator.pop(context, true),
                    ),
              child: Text(context.t('Submit request')),
            ),
          ),
        ],
      ),
    );
  }
}
