import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/outreach.dart';
import 'package:perioxia_crm/data/repositories/outreach_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/outreach/outreach_providers.dart';
import 'package:perioxia_crm/features/outreach/presentation/outreach_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const audienceOptions = {
  'leads': 'Leads with email',
  'clients': 'Clients with email',
};

/// English label of an audience code.
String audienceLabel(String audience) => switch (audience) {
  'leads' => 'Leads',
  'clients' => 'Clients',
  'ids' => 'Selected records',
  _ => audience,
};

String totalsText(BuildContext context, SendTotals totals) => context.t(
  'Sent {sent}, skipped {skipped}, failed {failed}',
  {'sent': totals.sent, 'skipped': totals.skipped, 'failed': totals.failed},
);

class CampaignsScreen extends ConsumerWidget {
  const CampaignsScreen({super.key});

  Future<void> _create(BuildContext context) async {
    final router = GoRouter.of(context);
    int? created;
    await showSheet(context, _CampaignForm(onCreated: (id) => created = id));
    if (created != null) router.push('/campaigns/$created');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t('Email campaigns'))),
    floatingActionButton: ref.watch(canManageOutreachProvider)
        ? FloatingActionButton.extended(
            onPressed: () => _create(context),
            icon: const Icon(Icons.add),
            label: Text(context.t('New campaign')),
          )
        : null,
    body: AsyncView<List<Campaign>>(
      value: ref.watch(campaignsProvider),
      onRetry: () => ref.invalidate(campaignsProvider),
      data: (campaigns) => RefreshIndicator(
        onRefresh: () => ref.refresh(campaignsProvider.future),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
          children: [
            Muted(
              context.t(
                'One message to leads or clients, sent through the CRM mailbox or SMTP. Max 50 recipients. Not Mailchimp.',
              ),
            ),
            const SizedBox(height: 12),
            if (campaigns.isEmpty) Text(context.t('No campaigns yet.')),
            for (final campaign in campaigns)
              AdminCard(
                onTap: () => context.push('/campaigns/${campaign.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(campaign.name),
                    Muted(
                      '${context.t(statusLabel(campaign.status))} · ${context.t(audienceLabel(campaign.audience))}',
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _CampaignForm extends ConsumerStatefulWidget {
  const _CampaignForm({required this.onCreated});

  final ValueChanged<int> onCreated;

  @override
  ConsumerState<_CampaignForm> createState() => _CampaignFormState();
}

class _CampaignFormState extends ConsumerState<_CampaignForm> {
  final _name = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  String _audience = 'leads';

  @override
  void dispose() {
    _name.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  bool get _ready =>
      [_name, _subject, _body].every((field) => field.text.trim().isNotEmpty);

  Future<void> _save(WriteRunner run) {
    final navigator = Navigator.of(context);
    return run(
      () async {
        widget.onCreated(
          await ref.read(outreachRepositoryProvider).createCampaign({
            'name': _name.text.trim(),
            'subject': _subject.text.trim(),
            'body': _body.text,
            'audience': _audience,
          }),
        );
        ref.invalidate(campaignsProvider);
      },
      success: 'Campaign created',
      onSuccess: navigator.pop,
    );
  }

  Widget _templates() => InlineView<List<EmailTemplate>>(
    value: ref.watch(emailTemplatesProvider),
    onRetry: () => ref.invalidate(emailTemplatesProvider),
    data: (templates) => templates.isEmpty
        ? const SizedBox.shrink()
        : Picker<int>(
            label: 'Insert template',
            value: 0,
            translate: false,
            options: {
              0: context.t('Choose a template'),
              for (final template in templates) template.id: template.name,
            },
            onChanged: (id) {
              for (final template in templates) {
                if (template.id != id) continue;
                setState(() {
                  _subject.text = template.subject;
                  _body.text = template.body;
                });
              }
            },
          ),
  );

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'New campaign',
    children: [
      Field(_name, 'Name', onChanged: () => setState(() {})),
      // Offered only while nothing would be overwritten.
      if (_body.text.trim().isEmpty) _templates(),
      Field(_subject, 'Subject', onChanged: () => setState(() {})),
      Field(_body, 'Body', lines: 4, onChanged: () => setState(() {})),
      Picker<String>(
        label: 'Audience',
        value: _audience,
        options: audienceOptions,
        onChanged: (value) => setState(() => _audience = value),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || !_ready ? null : () => _save(run),
          child: Text(context.t('Create draft')),
        ),
      ),
    ],
  );
}

class CampaignDetailScreen extends ConsumerWidget {
  const CampaignDetailScreen({super.key, required this.campaignId});

  final int campaignId;

  Future<void> _send(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Campaign campaign,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Send campaign?'),
      message: context.t(
        'Email "{name}" to {audience} now? This cannot be undone.',
        {
          'name': campaign.name,
          'audience': context.t(audienceOptions[campaign.audience]!),
        },
      ),
      confirm: context.t('Send'),
    );
    if (!yes || !context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    await runWithNote(context, run, () async {
      try {
        final totals = await ref
            .read(outreachRepositoryProvider)
            .sendCampaign(campaign.id);
        return context.mounted ? totalsText(context, totals) : '';
      } finally {
        // A send that timed out or failed part way may still have gone out.
        container.invalidate(campaignProvider(campaign.id));
        container.invalidate(campaignsProvider);
      }
    });
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Campaign campaign,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Delete campaign?'),
      message: campaign.name,
      confirm: context.t('Delete'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    final router = GoRouter.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    await run(
      () => ref.read(outreachRepositoryProvider).deleteCampaign(campaign.id),
      success: 'Campaign deleted',
      onSuccess: () {
        router.pop();
        container.invalidate(campaignsProvider);
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = ref.watch(canManageOutreachProvider);
    final role = appRoleOf(ref.watch(authProvider).user);
    return LoadedScreen<Campaign>(
      title: 'Email campaigns',
      provider: campaignProvider(campaignId),
      children: (context, campaign) => [
        Text(campaign.name, style: Theme.of(context).textTheme.titleLarge),
        Muted(
          '${context.t(statusLabel(campaign.status))} · ${context.t(audienceLabel(campaign.audience))}',
        ),
        const SizedBox(height: 12),
        Text(campaign.subject, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        SelectableText(campaign.body),
        const SizedBox(height: 16),
        if (canManage)
          WriteBuilder(
            builder: (context, run) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (campaign.isDraft)
                  FilledButton(
                    style: tallButton,
                    onPressed: run == null
                        ? null
                        : () => _send(context, ref, run, campaign),
                    child: Text(context.t('Send')),
                  ),
                OutlinedButton(
                  onPressed: run == null
                      ? null
                      : () => _delete(context, ref, run, campaign),
                  child: Text(context.t('Delete')),
                ),
              ],
            ),
          ),
        if (canAccess('/settings/email', role))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.push('/settings/email'),
              child: Text(context.t('Mailbox settings')),
            ),
          ),
        if (campaign.recipients.isNotEmpty) ...[
          SectionTitle(context.t('Recipients')),
          for (final recipient in campaign.recipients)
            InfoRow(
              (recipient.email ?? '').isEmpty
                  ? context.t('(no email)')
                  : recipient.email!,
              context.t(statusLabel(recipient.status)),
            ),
        ],
      ],
    );
  }
}
