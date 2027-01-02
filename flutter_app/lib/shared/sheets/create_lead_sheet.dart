import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/features/team/team_providers.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class CreateLeadSheet extends ConsumerStatefulWidget {
  const CreateLeadSheet({super.key, this.onCreated});

  /// Called with the created lead's owner id (or null when open to claim).
  final ValueChanged<int?>? onCreated;

  @override
  ConsumerState<CreateLeadSheet> createState() => _CreateLeadSheetState();
}

class _CreateLeadSheetState extends ConsumerState<CreateLeadSheet> {
  final _name = TextEditingController();
  final _company = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _service = TextEditingController();
  final _note = TextEditingController();
  String _source = '';
  int? _teamId;
  int? _assigneeId;
  int? _ownerId;

  static const _sources = [
    'Website',
    'Referral',
    'Cold Call',
    'LinkedIn',
    'Other',
  ];

  @override
  void dispose() {
    for (final field in [_name, _company, _email, _phone, _service, _note]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _create(int? teamId) async {
    if (_name.text.trim().isEmpty) {
      throw const ApiException(message: 'Name is required');
    }
    final mine = ref.read(myTeamsProvider).value;
    final effectiveTeamId =
        teamId ??
        mine?.activeTeamId ??
        (mine != null && mine.teams.isNotEmpty ? mine.teams.first.id : null);
    String? filled(TextEditingController field) =>
        field.text.trim().isEmpty ? null : field.text.trim();
    _ownerId = await ref.read(leadRepositoryProvider).createLead({
      'name': _name.text.trim(),
      'company': ?filled(_company),
      'email': ?filled(_email),
      'phone': ?filled(_phone),
      if (_source.isNotEmpty) 'source': _source,
      'service_type': ?filled(_service),
      'notes': ?filled(_note),
      'team_id': ?effectiveTeamId,
      'assigned_to_id': ?_assigneeId,
    });
  }

  void _created() {
    ref.read(leadsRevisionProvider.notifier).bump();
    widget.onCreated?.call(_ownerId);
    final messenger = ScaffoldMessenger.of(context);
    final message = context.t(
      _ownerId == null
          ? 'Lead created. It is open for your team to claim.'
          : 'Lead created',
    );
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    int lines = 1,
  }) => TextField(
    controller: controller,
    keyboardType: keyboard,
    minLines: lines,
    maxLines: lines,
    textCapitalization: keyboard == null
        ? TextCapitalization.sentences
        : TextCapitalization.none,
    decoration: InputDecoration(labelText: context.t(label)),
  );

  Widget _assignee(int? teamId) => ref
      .watch(teammatesProvider(teamId))
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Row(
          children: [
            Expanded(
              child: Text(
                context.t(errorMessage(error)),
                style: TextStyle(color: context.desk.error),
              ),
            ),
            TextButton(
              onPressed: () => ref.invalidate(teammatesProvider(teamId)),
              child: Text(context.t('Retry')),
            ),
          ],
        ),
        data: (members) => DropdownButtonFormField<int?>(
          key: ValueKey(teamId),
          initialValue: _assigneeId,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: context.t('Assign To'),
            helperText: context.t(
              'Open to Anyone lets any sales exec in the team claim it.',
            ),
            helperMaxLines: 3,
          ),
          items: [
            DropdownMenuItem(child: Text(context.t('Open to Anyone'))),
            for (final Teammate member in members)
              DropdownMenuItem(
                value: member.id,
                child: Text(member.name, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (value) => _assigneeId = value,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final teams = ref.watch(myTeamsProvider);
    return SheetFrame(
      title: 'Add New Lead',
      children: [
        _field(_name, 'Name *'),
        _field(_company, 'Company'),
        _field(_email, 'Email', keyboard: TextInputType.emailAddress),
        _field(_phone, 'Phone', keyboard: TextInputType.phone),
        ...teams.when(
          loading: () => const [LinearProgressIndicator()],
          error: (error, _) => [
            Text(
              context.t(errorMessage(error)),
              style: TextStyle(color: context.desk.error),
            ),
            TextButton(
              onPressed: () => ref.invalidate(myTeamsProvider),
              child: Text(context.t('Retry')),
            ),
          ],
          data: (mine) {
            final defaultTeamId =
                mine.activeTeamId ??
                (mine.teams.isNotEmpty ? mine.teams.first.id : null);
            final teamId = _teamId ?? defaultTeamId;
            if (_teamId == null && defaultTeamId != null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _teamId == null) {
                  setState(() => _teamId = defaultTeamId);
                }
              });
            }
            return [
              if (mine.teams.length > 1)
                DropdownButtonFormField<int>(
                  initialValue: teamId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.t('Team')),
                  items: [
                    for (final team in mine.teams)
                      DropdownMenuItem(
                        value: team.id,
                        child: Text(team.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    _teamId = value;
                    _assigneeId = null;
                  }),
                ),
              if (role == AppRole.manager || role == AppRole.md)
                _assignee(teamId),
            ];
          },
        ),
        DropdownButtonFormField<String>(
          initialValue: _source,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('Source')),
          items: [
            DropdownMenuItem(
              value: '',
              child: Text(context.t('Select Source')),
            ),
            for (final source in _sources)
              DropdownMenuItem(value: source, child: Text(context.t(source))),
          ],
          onChanged: (value) => _source = value ?? '',
        ),
        _field(_service, 'Service Interested In'),
        _field(_note, 'Initial Note', lines: 3),
        WriteButton(
          label: 'Create Lead',
          write: () => _create(_teamId),
          onSuccess: _created,
        ),
      ],
    );
  }
}
