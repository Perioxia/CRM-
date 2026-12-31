import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/repositories/case_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/cases/presentation/case_widgets.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart'
    show publicUrl;
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Customer requests, as on `/cases`.
class CasesScreen extends ConsumerWidget {
  const CasesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final canManage = role == AppRole.admin || role == AppRole.md;
    final cases = casesProvider(null);
    void reload() {
      ref.invalidate(cases);
      ref.invalidate(caseFormProvider);
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.t('Cases'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showSheet(context, const CaseSheet()),
        icon: const Icon(Icons.add),
        label: Text(context.t('New case')),
      ),
      body: RefreshIndicator(
        onRefresh: () async => reload(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
          children: [
            _WebForm(canManage: canManage),
            AsyncView<List<SupportCase>>(
              value: ref.watch(cases),
              onRetry: reload,
              data: (rows) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        context.t('No cases yet.'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  for (final row in rows)
                    _CaseCard(
                      key: ValueKey(row.id),
                      item: row,
                      canDelete: canManage,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WebForm extends ConsumerWidget {
  const _WebForm({required this.canManage});

  final bool canManage;

  Future<void> _toggle(
    BuildContext context,
    WriteRunner run,
    CaseForm form,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final label = form.isActive ? 'Disable form' : 'Enable form';
    final yes = await confirmAction(
      context,
      title: context.t(label),
      message: context.t(
        form.isActive
            ? 'The public web-to-case form will stop taking requests.'
            : 'Anyone with the link will be able to send a case.',
      ),
      confirm: context.t(label),
      destructive: form.isActive,
    );
    if (!yes || !context.mounted) return;
    await run(() async {
      await container
          .read(caseRepositoryProvider)
          .setFormActive(!form.isActive);
      container.invalidate(caseFormProvider);
    });
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Web-to-case',
    child: AsyncView<CaseForm>(
      value: ref.watch(caseFormProvider),
      onRetry: () => ref.invalidate(caseFormProvider),
      data: (form) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MutedText(context.t(form.isActive ? 'active' : 'off')),
          CopyRow(title: 'Public form', value: publicUrl(form.publicPath)),
          if (canManage)
            WriteBuilder(
              builder: (context, run) => Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: run == null
                      ? null
                      : () => _toggle(context, run, form),
                  child: Text(
                    context.t(form.isActive ? 'Disable form' : 'Enable form'),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _CaseCard extends ConsumerWidget {
  const _CaseCard({super.key, required this.item, required this.canDelete});

  final SupportCase item;
  final bool canDelete;

  Future<void> _delete(BuildContext context, WriteRunner run) async {
    final container = ProviderScope.containerOf(context, listen: false);
    final yes = await confirmAction(
      context,
      title: context.t('Delete case'),
      message: context.t('Delete case "{name}"? This cannot be undone.', {
        'name': item.subject,
      }),
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    await run(() async {
      await container.read(caseRepositoryProvider).delete(item.id);
      container.invalidate(casesProvider);
    }, success: 'Case deleted');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => RecordCard(
    child: WriteBuilder(
      builder: (context, run) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.subject, style: Theme.of(context).textTheme.titleSmall),
          MutedText(
            [
              context.t(item.source),
              ?item.requesterEmail,
              formatDateTime(item.createdAt),
            ].join(' · '),
          ),
          const SizedBox(height: 4),
          Text(item.body),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final status in caseStatuses)
                ChoiceChip(
                  label: Text(context.t(caseStatusLabels[status]!)),
                  selected: item.status == status,
                  onSelected: run == null || item.status == status
                      ? null
                      : (_) {
                          final container = ProviderScope.containerOf(
                            context,
                            listen: false,
                          );
                          run(() async {
                            await container
                                .read(caseRepositoryProvider)
                                .setStatus(item.id, status);
                            container.invalidate(casesProvider);
                          });
                        },
                ),
              if (canDelete)
                IconButton(
                  tooltip: context.t('Delete'),
                  icon: const Icon(Icons.delete_outline),
                  onPressed: run == null ? null : () => _delete(context, run),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
