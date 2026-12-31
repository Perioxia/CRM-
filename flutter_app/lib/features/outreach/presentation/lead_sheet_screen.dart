import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class LeadSheetScreen extends StatelessWidget {
  const LeadSheetScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<LeadSheet>(
    title: 'Google Sheet leads',
    provider: leadSheetProvider,
    children: (context, sheet) => [
      Muted(
        context.t(
          'New rows with a new email or phone are added. Matching leads stay as they are.',
        ),
      ),
      const SizedBox(height: 16),
      _SheetForm(sheet: sheet),
    ],
  );
}

class _SheetForm extends ConsumerStatefulWidget {
  const _SheetForm({required this.sheet});

  final LeadSheet sheet;

  @override
  ConsumerState<_SheetForm> createState() => _SheetFormState();
}

class _SheetFormState extends ConsumerState<_SheetForm> {
  final _url = TextEditingController();

  @override
  void initState() {
    super.initState();
    _url.text = widget.sheet.url ?? '';
  }

  @override
  void didUpdateWidget(_SheetForm old) {
    super.didUpdateWidget(old);
    if (old.sheet.url != widget.sheet.url) _url.text = widget.sheet.url ?? '';
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _sync() async {
    final container = ProviderScope.containerOf(context, listen: false);
    try {
      await ref.read(outreachRepositoryProvider).syncLeadSheet();
    } finally {
      // The server records why a sync failed, so reload either way.
      container.invalidate(leadSheetProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sheet = widget.sheet;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(
          _url,
          'Google Sheets link',
          hint: 'https://docs.google.com/spreadsheets/d/...',
          keyboard: TextInputType.url,
          code: true,
        ),
        Muted(
          context.t(
            'Share the sheet as Anyone with the link can view. The first row must be column names, including a name column.',
          ),
        ),
        const SizedBox(height: 4),
        Muted(
          context.t(
            'Sync now pulls the latest rows. The reminder job pulls them too. Google does not notify this CRM the moment a cell changes.',
          ),
        ),
        if (sheet.lastResult != null) ...[
          const SizedBox(height: 12),
          Text(
            [
              '${context.t('Last sync')}: ${sheet.lastResult}',
              if (sheet.lastSyncedAt != null)
                formatDateTime(sheet.lastSyncedAt),
            ].join(' · '),
          ),
        ],
        const SizedBox(height: 16),
        WriteBuilder(
          builder: (context, run) => Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                style: tallButton,
                onPressed: run == null
                    ? null
                    : () => run(() async {
                        await ref
                            .read(outreachRepositoryProvider)
                            .saveLeadSheet(_url.text.trim());
                        ref.invalidate(leadSheetProvider);
                      }, success: 'Saved'),
                child: Text(context.t('Save')),
              ),
              OutlinedButton(
                onPressed: run == null || sheet.url == null
                    ? null
                    : () => run(_sync, success: 'Sheet synced'),
                child: Text(context.t('Sync now')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
