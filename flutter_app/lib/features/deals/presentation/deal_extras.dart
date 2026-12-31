import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/activity_forms.dart';
import 'package:perioxia_crm/features/activity/presentation/email_compose.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart'
    show publicUrl;
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Email, call and meeting of a deal; what they add shows under Activity.
class DealContact extends ConsumerWidget {
  const DealContact({super.key, required this.dealId});

  final int dealId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parent = ActivityParent.deal(dealId);
    ref.listen(
      activityRevisionProvider,
      (_, _) => ref.read(pipelineRevisionProvider.notifier).bump(),
    );
    return Section(
      title: 'Contact',
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, icon, sheet) in [
              (
                'Send email',
                Icons.send_outlined,
                SendEmailSheet(parent: parent),
              ),
              ('Log call', Icons.add_call, LogCallSheet(parent: parent)),
              (
                'Schedule meeting',
                Icons.event_outlined,
                ScheduleMeetingSheet(parent: parent),
              ),
            ])
              OutlinedButton.icon(
                onPressed: () => showSheet(context, sheet),
                icon: Icon(icon),
                label: Text(context.t(label)),
              ),
          ],
        ),
      ],
    );
  }
}

/// The public link of one quote: create, replace or revoke it.
class QuoteShare extends ConsumerStatefulWidget {
  const QuoteShare({super.key, required this.quote});

  final Quote quote;

  @override
  ConsumerState<QuoteShare> createState() => _QuoteShareState();
}

class _QuoteShareState extends ConsumerState<QuoteShare> {
  String? _url;

  Future<void> _create(BuildContext context, WriteRunner run) async {
    final repository = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    if (widget.quote.shareActive &&
        !await confirmAction(
          context,
          title: 'New share link?',
          message: 'The current link for {number} will stop working.',
          action: 'Create new link',
          args: {'number': widget.quote.number},
        )) {
      return;
    }
    await run(() async {
      final path = await repository.createQuoteShare(widget.quote.id);
      if (mounted) setState(() => _url = publicUrl(path));
      revision.bump();
    }, success: 'Share link ready');
  }

  Future<void> _revoke(BuildContext context, WriteRunner run) async {
    final repository = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    final confirmed = await confirmAction(
      context,
      title: 'Revoke share link?',
      message: 'The client will no longer be able to open {number}.',
      action: 'Revoke',
      args: {'number': widget.quote.number},
    );
    if (!confirmed) return;
    await run(() async {
      await repository.revokeQuoteShare(widget.quote.id);
      if (mounted) setState(() => _url = null);
      revision.bump();
    }, success: 'Share link revoked');
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.quote.shareActive || _url != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: WriteBuilder(
        builder: (context, run) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: run == null ? null : () => _create(context, run),
                  icon: const Icon(Icons.link, size: 18),
                  label: Text(
                    '${context.t(active ? 'Regenerate link' : 'Share link')} · ${widget.quote.number}',
                  ),
                ),
                if (active)
                  TextButton(
                    onPressed: run == null ? null : () => _revoke(context, run),
                    child: Text(context.t('Revoke link')),
                  ),
              ],
            ),
            if (_url != null) CopyRow(title: 'Share link', value: _url!),
          ],
        ),
      ),
    );
  }
}
