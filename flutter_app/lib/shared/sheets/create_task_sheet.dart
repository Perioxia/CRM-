import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/task_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/sheets/task_fields.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class CreateTaskSheet extends ConsumerStatefulWidget {
  const CreateTaskSheet({
    super.key,
    this.leadId,
    this.clientId,
    required this.onCreated,
  });

  final int? leadId;
  final int? clientId;
  final VoidCallback onCreated;

  @override
  ConsumerState<CreateTaskSheet> createState() => _CreateTaskSheetState();
}

class _CreateTaskSheetState extends ConsumerState<CreateTaskSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _priority = 'medium';
  DateTime _due = DateTime.now();
  int? _assigneeId;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      throw const ApiException(message: 'Title is required');
    }
    final description = _description.text.trim();
    await ref.read(taskRepositoryProvider).createTask({
      'title': title,
      if (description.isNotEmpty) 'description': description,
      'priority': _priority,
      'due_date': formatApiDate(_due),
      'lead_id': ?widget.leadId,
      'client_id': ?widget.clientId,
      'assigned_to_id': ?_assigneeId,
    });
  }

  /// A rep's tasks are their own; a manager or md may give one to a rep.
  Widget _assignee() => ref
      .watch(teammatesProvider(null))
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
              onPressed: () => ref.invalidate(teammatesProvider(null)),
              child: Text(context.t('Retry')),
            ),
          ],
        ),
        data: (members) => DropdownButtonFormField<int?>(
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('Assign To')),
          items: [
            DropdownMenuItem(child: Text(context.t('Myself'))),
            for (final member in members)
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
    return SheetFrame(
      title: 'New Task',
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: context.t('Title *')),
        ),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: context.t('Description (optional)'),
          ),
        ),
        PriorityField(
          initialValue: _priority,
          onChanged: (value) => _priority = value,
        ),
        DueDateField(
          value: _due,
          onChanged: (value) => setState(() => _due = value),
        ),
        if (role == AppRole.manager || role == AppRole.md) _assignee(),
        WriteButton(
          label: 'Create Task',
          success: 'Task created',
          write: _create,
          onSuccess: () {
            widget.onCreated();
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
