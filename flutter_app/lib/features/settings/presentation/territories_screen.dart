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

const _matchFields = {'service_type': 'Service type', 'source': 'Source'};

class TerritoriesScreen extends StatelessWidget {
  const TerritoriesScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<TerritorySetup>(
    title: 'Territories',
    provider: territoriesProvider,
    children: (context, setup) {
      final names = {for (final team in setup.teams) team.id: team.name};
      return [
        Text(
          context.t(
            'Route new leads to teams by service type or source. Lower priority runs first.',
          ),
        ),
        SectionTitle(context.t('Create territory')),
        if (setup.teams.isEmpty)
          Muted(context.t('No teams available'))
        else
          _CreateTerritory(teams: names),
        SectionTitle(
          context.t('Territories ({count})', {
            'count': setup.territories.length,
          }),
        ),
        if (setup.territories.isEmpty)
          Muted(
            context.t(
              'No territories yet. Create one above to start routing leads.',
            ),
          ),
        for (final territory in setup.territories)
          _TerritoryCard(
            key: ValueKey(territory.id),
            territory: territory,
            team:
                names[territory.teamId] ??
                context.t('Team #{id}', {'id': territory.teamId}),
          ),
      ];
    },
  );
}

class _CreateTerritory extends ConsumerStatefulWidget {
  const _CreateTerritory({required this.teams});

  final Map<int, String> teams;

  @override
  ConsumerState<_CreateTerritory> createState() => _CreateTerritoryState();
}

class _CreateTerritoryState extends ConsumerState<_CreateTerritory> {
  final _name = TextEditingController();
  final _priority = TextEditingController(text: '100');
  int? _teamId;

  @override
  void dispose() {
    _name.dispose();
    _priority.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final teamId = widget.teams.containsKey(_teamId)
        ? _teamId!
        : widget.teams.keys.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: context.t('Territory name')),
        ),
        const SizedBox(height: 12),
        Picker<int>(
          label: 'Team',
          value: teamId,
          options: widget.teams,
          translate: false,
          onChanged: (value) => setState(() => _teamId = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _priority,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            labelText: context.t('Priority (lower first)'),
          ),
        ),
        const SizedBox(height: 12),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            style: tallButton,
            onPressed: run == null || _name.text.trim().isEmpty
                ? null
                : () => run(
                    () => ref
                        .read(settingsRepositoryProvider)
                        .createTerritory(
                          _name.text.trim(),
                          teamId,
                          int.tryParse(_priority.text.trim()) ?? 100,
                        ),
                    success: 'Territory created',
                    onSuccess: () {
                      _name.clear();
                      _priority.text = '100';
                      ref.invalidate(territoriesProvider);
                    },
                  ),
            child: Text(context.t('Create territory')),
          ),
        ),
      ],
    );
  }
}

class _TerritoryCard extends ConsumerStatefulWidget {
  const _TerritoryCard({
    super.key,
    required this.territory,
    required this.team,
  });

  final Territory territory;
  final String team;

  @override
  ConsumerState<_TerritoryCard> createState() => _TerritoryCardState();
}

class _TerritoryCardState extends ConsumerState<_TerritoryCard> {
  final _value = TextEditingController();
  String _field = _matchFields.keys.first;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  SettingsRepository get _repo => ref.read(settingsRepositoryProvider);

  void _reload() => ref.invalidate(territoriesProvider);

  Future<void> _remove(
    WriteRunner run, {
    required String title,
    required String message,
    required Future<void> Function() write,
    required String done,
  }) async {
    final ok = await confirmAction(
      context,
      title: title,
      message: message,
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await run(write, success: done, onSuccess: _reload);
  }

  @override
  Widget build(BuildContext context) {
    final territory = widget.territory;
    return AdminCard(
      child: WriteBuilder(
        builder: (context, run) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        territory.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Muted(
                        [
                          widget.team,
                          context.t('priority {value}', {
                            'value': territory.priority,
                          }),
                          if (!territory.isActive) context.t('inactive'),
                        ].join(' · '),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: context.t('Delete {name}', {'name': territory.name}),
                  icon: Icon(Icons.delete_outline, color: context.desk.error),
                  onPressed: run == null
                      ? null
                      : () => _remove(
                          run,
                          title: context.t('Delete territory?'),
                          message: context.t(
                            'Delete "{name}" and all its rules?',
                            {'name': territory.name},
                          ),
                          write: () => _repo.deleteTerritory(territory.id),
                          done: 'Territory deleted',
                        ),
                ),
              ],
            ),
            if (territory.rules.isEmpty)
              Muted(context.t('No rules — this territory will never match.')),
            for (final rule in territory.rules)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.t(_matchFields[rule.field] ?? rule.field)} = ${rule.value}',
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('Delete rule {value}', {
                      'value': rule.value,
                    }),
                    icon: const Icon(Icons.close, size: 20),
                    onPressed: run == null
                        ? null
                        : () => _remove(
                            run,
                            title: context.t('Delete rule?'),
                            message: context.t(
                              'Leads matching "{value}" are no longer routed by {name}.',
                              {'value': rule.value, 'name': territory.name},
                            ),
                            write: () => _repo.deleteTerritoryRule(
                              territory.id,
                              rule.id,
                            ),
                            done: 'Rule removed',
                          ),
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Picker<String>(
              label: 'Match field',
              value: _field,
              options: _matchFields,
              onChanged: (value) => setState(() => _field = value),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _value,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: context.t('Match value')),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: tallButton,
              onPressed: run == null || _value.text.trim().isEmpty
                  ? null
                  : () => run(
                      () => _repo.addTerritoryRule(
                        territory.id,
                        _field,
                        _value.text.trim(),
                      ),
                      success: 'Rule added',
                      onSuccess: () {
                        _value.clear();
                        _reload();
                      },
                    ),
              child: Text(context.t('Add rule')),
            ),
          ],
        ),
      ),
    );
  }
}
