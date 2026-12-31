import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/import_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/imports/presentation/csv_import_screen.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef MenuAction = ({String label, VoidCallback onTap});

/// App bar menu with "Import CSV" and "Undo last import", after any [first]
/// actions of the screen. [onChanged] runs once records were added or removed.
class ImportMenuButton extends ConsumerWidget {
  const ImportMenuButton({
    super.key,
    required this.kind,
    required this.onChanged,
    this.first = const [],
  });

  final ImportKind kind;
  final VoidCallback onChanged;
  final List<MenuAction> first;

  Future<void> _import(BuildContext context) async {
    if (await CsvImportScreen.open(context, kind)) onChanged();
  }

  Future<void> _undo(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    ImportBatch batch,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final yes = await confirmAction(
      context,
      title: context.t('Undo last import'),
      message: context.t(
        'Remove the {count} {kind} added by the last import? Records already in use are kept.',
        {'count': batch.itemCount, 'kind': context.t(kind.name)},
      ),
      confirm: context.t('Undo last import'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    ({int removed, int skipped})? result;
    await run(
      () async {
        try {
          result = await container.read(importRepositoryProvider).undo();
        } finally {
          container.invalidate(lastImportProvider);
        }
      },
      onSuccess: () {
        onChanged();
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              context.t('Removed {removed}, kept {skipped}.', {
                'removed': result!.removed,
                'skipped': result!.skipped,
              }),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(lastImportProvider);
    return WriteBuilder(
      builder: (context, run) {
        final actions = <MenuAction>[
          ...first,
          (label: 'Import CSV', onTap: () => _import(context)),
          ...last.when(
            data: (batch) => [
              if (run != null &&
                  batch != null &&
                  batch.entityType == kind.entityType &&
                  batch.itemCount > 0)
                (
                  label: 'Undo last import',
                  onTap: () => _undo(context, ref, run, batch),
                ),
            ],
            loading: () => const [],
            error: (_, _) => [
              (
                label: 'Could not check the last import. Retry',
                onTap: () => ref.invalidate(lastImportProvider),
              ),
            ],
          ),
        ];
        return PopupMenuButton<MenuAction>(
          tooltip: context.t('More actions'),
          onSelected: (action) => action.onTap(),
          itemBuilder: (_) => [
            for (final action in actions)
              PopupMenuItem(
                value: action,
                child: Text(context.t(action.label)),
              ),
          ],
        );
      },
    );
  }
}
