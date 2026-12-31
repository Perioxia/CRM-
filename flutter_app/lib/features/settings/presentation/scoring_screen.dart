import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _stringOps = ['eq', 'ne', 'in', 'is_set', 'is_empty'];
const _enumOps = ['eq', 'ne', 'in'];
const _presenceOps = ['is_set', 'is_empty'];
const _numberOps = ['eq', 'ne', 'gt', 'gte', 'lt', 'lte'];

const _fields = <String, Map<String, (String, List<String>)>>{
  'lead': {
    'source': ('Source', _stringOps),
    'industry': ('Industry', _stringOps),
    'status': ('Status', _enumOps),
    'email': ('Email', _presenceOps),
    'phone': ('Phone', _presenceOps),
    'website': ('Website', _presenceOps),
    'days_since_last_contact': ('Days since last contact', _numberOps),
    'age_days': ('Age (days)', _numberOps),
  },
  'deal': {
    'amount': ('Amount', _numberOps),
    'stage_id': ('Stage id', _enumOps),
    'probability': ('Probability', _numberOps),
    'days_to_expected_close': ('Days to expected close', _numberOps),
    'age_days': ('Age (days)', _numberOps),
  },
};

const _operators = {
  'eq': '=',
  'ne': '≠',
  'in': 'in',
  'gt': '>',
  'gte': '≥',
  'lt': '<',
  'lte': '≤',
  'is_set': 'is set',
  'is_empty': 'is empty',
};

bool _takesValue(String operator) => !_presenceOps.contains(operator);

class ScoringScreen extends ConsumerStatefulWidget {
  const ScoringScreen({super.key});

  @override
  ConsumerState<ScoringScreen> createState() => _ScoringScreenState();
}

class _ScoringScreenState extends ConsumerState<ScoringScreen> {
  String _entity = 'lead';

  Future<void> _recompute(WriteRunner run) async {
    final entity = _entity;
    var updated = 0;
    await run(
      () async => updated = await ref
          .read(settingsRepositoryProvider)
          .recomputeScores(entity),
      onSuccess: () => showNote(
        context,
        context.t(
          entity == 'lead'
              ? 'Recomputed {count} leads'
              : 'Recomputed {count} deals',
          {'count': updated},
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = scoringRulesProvider(_entity);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Lead & deal scoring'))),
      body: FormList(
        children: [
          Text(
            context.t(
              'Add point rules; each matching rule adds (or subtracts) its points. Scores refresh on create/update and when rules change.',
            ),
          ),
          const SizedBox(height: 12),
          SegmentedButton<String>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: 'lead', label: Text(context.t('Leads'))),
              ButtonSegment(value: 'deal', label: Text(context.t('Deals'))),
            ],
            selected: {_entity},
            onSelectionChanged: (value) =>
                setState(() => _entity = value.first),
          ),
          const SizedBox(height: 8),
          WriteBuilder(
            builder: (context, run) => OutlinedButton.icon(
              style: tallButton,
              onPressed: run == null ? null : () => _recompute(run),
              icon: const Icon(Icons.refresh),
              label: Text(context.t('Recompute now')),
            ),
          ),
          SectionTitle(context.t('Add rule')),
          _AddRule(key: ValueKey(_entity), entity: _entity),
          SectionTitle(context.t('Rules')),
          InlineView<List<ScoringRule>>(
            value: ref.watch(provider),
            onRetry: () => ref.invalidate(provider),
            data: (rules) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (rules.isEmpty)
                  Muted(
                    context.t(
                      'No rules yet. Until you add one, every score is 0.',
                    ),
                  ),
                for (final rule in rules)
                  _Rule(key: ValueKey(rule.id), entity: _entity, rule: rule),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddRule extends ConsumerStatefulWidget {
  const _AddRule({super.key, required this.entity});

  final String entity;

  @override
  ConsumerState<_AddRule> createState() => _AddRuleState();
}

class _AddRuleState extends ConsumerState<_AddRule> {
  late final _options = _fields[widget.entity]!;
  late String _field = _options.keys.first;
  late String _operator = _options[_field]!.$2.first;
  final _value = TextEditingController();
  final _points = TextEditingController(text: '10');

  @override
  void dispose() {
    _value.dispose();
    _points.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final operators = _options[_field]!.$2;
    final needsValue = _takesValue(_operator);
    final points = int.tryParse(_points.text.trim());
    final ready =
        points != null && (!needsValue || _value.text.trim().isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Picker<String>(
          label: 'Field',
          value: _field,
          options: {
            for (final entry in _options.entries) entry.key: entry.value.$1,
          },
          onChanged: (value) => setState(() {
            _field = value;
            final allowed = _options[value]!.$2;
            if (!allowed.contains(_operator)) _operator = allowed.first;
          }),
        ),
        const SizedBox(height: 12),
        Picker<String>(
          label: 'Operator',
          value: _operator,
          options: {for (final op in operators) op: _operators[op]!},
          onChanged: (value) => setState(() => _operator = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _value,
          enabled: needsValue,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: context.t('Value'),
            hintText: _operator == 'in' ? 'a, b, c' : null,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _points,
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('Points')),
        ),
        const SizedBox(height: 12),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null || !ready
                ? null
                : () => run(
                    () =>
                        ref.read(settingsRepositoryProvider).createScoringRule({
                          'entity_type': widget.entity,
                          'field': _field,
                          'operator': _operator,
                          'value': needsValue ? _value.text.trim() : null,
                          'points': points,
                        }),
                    success: 'Rule created',
                    onSuccess: () {
                      _value.clear();
                      _points.text = '10';
                      ref.invalidate(scoringRulesProvider(widget.entity));
                    },
                  ),
            child: Text(context.t('Add rule')),
          ),
        ),
      ],
    );
  }
}

class _Rule extends ConsumerWidget {
  const _Rule({super.key, required this.entity, required this.rule});

  final String entity;
  final ScoringRule rule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = [
      context.t(_fields[entity]![rule.field]?.$1 ?? rule.field),
      context.t(_operators[rule.operator] ?? rule.operator),
      if (_takesValue(rule.operator) && rule.value != null) rule.value!,
    ].join(' ');
    final points = rule.points >= 0 ? '+${rule.points}' : '${rule.points}';
    return AdminCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                Text(
                  points,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: rule.points < 0
                        ? context.desk.error
                        : context.desk.success,
                  ),
                ),
                if (!rule.isActive) Muted(context.t('inactive')),
              ],
            ),
          ),
          WriteBuilder(
            builder: (context, run) => IconButton(
              tooltip: context.t('Delete rule'),
              icon: Icon(Icons.delete_outline, color: context.desk.error),
              onPressed: run == null
                  ? null
                  : () async {
                      final ok = await confirmAction(
                        context,
                        title: context.t('Delete this scoring rule?'),
                        message: '$text → $points',
                        confirm: context.t('Delete'),
                        destructive: true,
                      );
                      if (!ok || !context.mounted) return;
                      await run(
                        () => ref
                            .read(settingsRepositoryProvider)
                            .deleteScoringRule(rule.id),
                        success: 'Rule deleted',
                        onSuccess: () =>
                            ref.invalidate(scoringRulesProvider(entity)),
                      );
                    },
            ),
          ),
        ],
      ),
    );
  }
}
