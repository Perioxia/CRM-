import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/task_repository.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/sheets/task_fields.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class ManagerCreateTaskSheet extends ConsumerStatefulWidget {
  const ManagerCreateTaskSheet({super.key, required this.onCreated});

  final VoidCallback onCreated;

  @override
  ConsumerState<ManagerCreateTaskSheet> createState() =>
      _ManagerCreateTaskSheetState();
}

class _ManagerCreateTaskSheetState
    extends ConsumerState<ManagerCreateTaskSheet> {
  final _title = TextEditingController();
  String _priority = 'medium';
  DateTime _due = DateTime.now().add(const Duration(days: 1));
  int? _assigneeId;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final title = _title.text.trim();
    final assigneeId = _assigneeId;
    if (title.isEmpty || assigneeId == null) {
      throw const ApiException(message: 'Title and assignee required');
    }
    await ref
        .read(taskRepositoryProvider)
        .createTeamTask(
          title: title,
          assigneeId: assigneeId,
          dueDate: formatApiDate(_due),
          priority: _priority,
        );
  }

  @override
  Widget build(BuildContext context) {
    return SheetFrame(
      title: 'Assign team task',
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: context.t('Title *')),
        ),
        ref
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
              data: (members) => DropdownButtonFormField<int>(
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: context.t('Assign to *'),
                ),
                items: [
                  for (final member in members)
                    DropdownMenuItem(
                      value: member.id,
                      child: Text(member.name, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => _assigneeId = value,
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
        WriteButton(
          label: 'Create & notify',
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
