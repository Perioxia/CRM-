import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/presentation/stage_move.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Asks for a name and writes it; [create] is disabled while it runs.
class NameDialog extends StatefulWidget {
  const NameDialog({
    super.key,
    required this.title,
    required this.label,
    required this.success,
    required this.create,
  });

  /// English source strings.
  final String title;
  final String label;
  final String success;
  final Future<void> Function(String name) create;

  @override
  State<NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      throw const ApiException(message: 'Name is required');
    }
    await widget.create(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t(widget.title)),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: 100,
      decoration: InputDecoration(labelText: context.t(widget.label)),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          onPressed: run == null
              ? null
              : () => run(
                  _save,
                  success: widget.success,
                  onSuccess: () => Navigator.pop(context),
                ),
          child: Text(context.t('Save')),
        ),
      ),
    ],
  );
}

/// The saved views; picking one applies its pipeline and view.
class SavedViewsSheet extends ConsumerWidget {
  const SavedViewsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SheetFrame(
    title: 'Saved views',
    children: [
      SizedBox(
        height: 320,
        child: AsyncView<List<SavedView>>(
          value: ref.watch(savedViewsProvider),
          onRetry: () => ref.invalidate(savedViewsProvider),
          isEmpty: (views) => views.isEmpty,
          emptyTitle: 'No saved views yet.',
          emptyIcon: Icons.bookmark_border,
          data: (views) => ListView(
            children: [
              for (final view in views)
                ListTile(
                  leading: const Icon(Icons.bookmark_outline),
                  title: Text(view.name),
                  onTap: () {
                    final filter = ref.read(dealFilterProvider.notifier);
                    filter.selectView(view.view);
                    if (view.pipelineId != null) {
                      filter.selectPipeline(view.pipelineId);
                    }
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

Future<void> saveCurrentView(BuildContext context, WidgetRef ref) {
  final filter = ref.read(dealFilterProvider);
  final container = ProviderScope.containerOf(context, listen: false);
  return showDialog<void>(
    context: context,
    builder: (_) => NameDialog(
      title: 'Save view',
      label: 'Name this view',
      success: 'View saved',
      create: (name) async {
        await container
            .read(dealRepositoryProvider)
            .saveView(name, view: filter.view, pipelineId: filter.pipelineId);
        container.invalidate(savedViewsProvider);
      },
    ),
  );
}

Future<void> newPipeline(BuildContext context) {
  final container = ProviderScope.containerOf(context, listen: false);
  return showDialog<void>(
    context: context,
    builder: (_) => NameDialog(
      title: 'New pipeline',
      label: 'Pipeline name',
      success: 'Pipeline created',
      create: (name) async {
        final id = await container
            .read(dealRepositoryProvider)
            .createPipeline(name);
        container.invalidate(pipelinesProvider);
        container.read(dealFilterProvider.notifier).selectPipeline(id);
      },
    ),
  );
}

Future<void> toggleBlueprint(BuildContext context, Pipeline pipeline) async {
  final container = ProviderScope.containerOf(context, listen: false);
  final enable = !pipeline.blueprintEnabled;
  final confirmed = await confirmAction(
    context,
    title: enable ? 'Enforce blueprint' : 'Stop enforcing blueprint',
    message: enable
        ? 'Deals in {name} cannot leave a stage until its required fields are filled.'
        : 'Deals in {name} can move without the required fields.',
    action: enable ? 'Enforce blueprint' : 'Stop enforcing blueprint',
    args: {'name': pipeline.name},
  );
  if (!confirmed || !context.mounted) return;
  await runWrite(context, () async {
    await container
        .read(dealRepositoryProvider)
        .setBlueprint(pipeline.id, enable);
    container.invalidate(pipelinesProvider);
    container.read(pipelineRevisionProvider.notifier).bump();
  }, success: 'Blueprint updated');
}

/// Which fields a deal needs before it may leave [stage].
class RequiredFieldsDialog extends StatefulWidget {
  const RequiredFieldsDialog({super.key, required this.stage});

  final BoardStage stage;

  @override
  State<RequiredFieldsDialog> createState() => _RequiredFieldsDialogState();
}

class _RequiredFieldsDialogState extends State<RequiredFieldsDialog> {
  late final _chosen = {...widget.stage.requiredFields};

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text('${context.t('Required to leave')}: ${widget.stage.name}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final field in dealRequiredFields.entries)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.t(field.value)),
            value: _chosen.contains(field.key),
            onChanged: (checked) => setState(() {
              checked! ? _chosen.add(field.key) : _chosen.remove(field.key);
            }),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          onPressed: run == null
              ? null
              : () {
                  final container = ProviderScope.containerOf(
                    context,
                    listen: false,
                  );
                  run(
                    () async {
                      await container
                          .read(dealRepositoryProvider)
                          .setRequiredFields(widget.stage.id, [
                            for (final field in dealRequiredFields.keys)
                              if (_chosen.contains(field)) field,
                          ]);
                      container.read(pipelineRevisionProvider.notifier).bump();
                    },
                    success: 'Saved',
                    onSuccess: () => Navigator.pop(context),
                  );
                },
          child: Text(context.t('Save')),
        ),
      ),
    ],
  );
}
