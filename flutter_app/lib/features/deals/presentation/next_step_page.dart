import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The upcoming task a deal needs before it can move forward.
class NextStepPage extends ConsumerStatefulWidget {
  const NextStepPage({super.key, required this.deal});

  final Deal deal;

  @override
  ConsumerState<NextStepPage> createState() => _NextStepPageState();
}

class _NextStepPageState extends ConsumerState<NextStepPage> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  String _due = formatApiDate(DateTime.now().add(const Duration(days: 1)));

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final repository = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    await repository.scheduleNextTask(
      dealId: widget.deal.id,
      title: _title.text.trim(),
      dueDate: _due,
      assigneeId: widget.deal.assignedToId ?? ref.read(authProvider).user?.id,
    );
    revision.bump();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('Schedule next step'))),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.deal.title),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            maxLength: 200,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: context.t('Task title')),
            validator: (value) => (value ?? '').trim().isEmpty
                ? context.t('Title is required')
                : null,
          ),
          DateField(
            label: 'Due date',
            value: _due,
            clearable: false,
            onChanged: (value) => setState(() => _due = value ?? _due),
          ),
          const SizedBox(height: 16),
          WriteBuilder(
            builder: (context, run) => FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
              onPressed: run == null
                  ? null
                  : () {
                      if (!_form.currentState!.validate()) return;
                      final navigator = Navigator.of(context);
                      run(
                        _save,
                        success: 'Next step scheduled',
                        onSuccess: navigator.pop,
                      );
                    },
              child: Text(context.t('Add next task')),
            ),
          ),
        ],
      ),
    ),
  );
}
