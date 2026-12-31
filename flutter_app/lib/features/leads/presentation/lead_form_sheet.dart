import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart'
    show publicUrl;
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The website form link and the chat widget snippet, and for the MD the team
/// their leads go to.
class LeadFormSheet extends ConsumerWidget {
  const LeadFormSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SheetFrame(
    title: 'Website form',
    children: [
      ref
          .watch(leadFormProvider)
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => ErrorBanner(
              message: context.t(errorMessage(error)),
              onRetry: () => ref.invalidate(leadFormProvider),
            ),
            data: _Form.new,
          ),
    ],
  );
}

class _Form extends ConsumerWidget {
  const _Form(this.form);

  final LeadForm form;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (form.teams.isNotEmpty)
        WriteBuilder(
          builder: (context, run) => DropdownButtonFormField<int?>(
            key: ValueKey(form.defaultTeamId),
            initialValue:
                form.teams.any((team) => team.id == form.defaultTeamId)
                ? form.defaultTeamId
                : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText: context.t('Website form default team'),
            ),
            items: [
              DropdownMenuItem(child: Text(context.t('No team'))),
              for (final team in form.teams)
                DropdownMenuItem(
                  value: team.id,
                  child: Text(team.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: run == null
                ? null
                : (value) => run(() async {
                    final container = ProviderScope.containerOf(
                      context,
                      listen: false,
                    );
                    try {
                      await container
                          .read(recordToolsRepositoryProvider)
                          .setLeadFormTeam(value);
                    } finally {
                      container.invalidate(leadFormProvider);
                    }
                  }, success: 'Saved'),
          ),
        ),
      CopyRow(title: 'Website form', value: publicUrl(form.publicPath)),
      CopyRow(
        title: 'Chat widget',
        value:
            '<script src="${publicUrl(form.embedScriptPath)}" async></script>',
      ),
    ],
  );
}
