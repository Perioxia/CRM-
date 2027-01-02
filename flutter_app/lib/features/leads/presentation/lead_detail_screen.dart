import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/privacy/privacy_section.dart';
import 'package:perioxia_crm/features/documents/presentation/documents_section.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/activity_panels.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/custom_fields/custom_values_section.dart';
import 'package:perioxia_crm/features/leads/lead_rules.dart';
import 'package:perioxia_crm/features/leads/presentation/assign_dialog.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_detail_sections.dart';
import 'package:perioxia_crm/features/leads/presentation/lead_edit_sheet.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/features/softphone/softphone_call_button.dart';
import 'package:perioxia_crm/shared/sheets/add_note_sheet.dart';
import 'package:perioxia_crm/shared/sheets/create_task_sheet.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

/// Loads the lead and everything shown around it again.
void reloadLead(ProviderContainer container, int leadId) {
  container.invalidate(leadDetailProvider(leadId));
  container.invalidate(leadDuplicatesProvider(leadId));
  container.invalidate(leadScoreProvider(leadId));
  container.read(leadsRevisionProvider.notifier).bump();
  container.read(activityRevisionProvider.notifier).bump();
}

/// Runs a change to the lead and reloads it, whether the server took it or not,
/// so the screen never keeps showing what someone else has since changed.
Future<void> changeLead(
  BuildContext context,
  int leadId,
  Future<void> Function(LeadRepository leads) change,
) async {
  final container = ProviderScope.containerOf(context, listen: false);
  try {
    await change(container.read(leadRepositoryProvider));
  } finally {
    reloadLead(container, leadId);
  }
}

class LeadDetailScreen extends ConsumerWidget {
  const LeadDetailScreen({super.key, required this.leadId});

  final int leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(leadDetailProvider(leadId));
    final user = ref.watch(authProvider).user;
    LeadRules rules(LeadDetail lead) =>
        LeadRules(lead: lead, role: appRoleOf(user), userId: user?.id);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Lead Details')),
        actions: value.whenOrNull(
          data: (lead) => _actions(context, rules(lead)),
        ),
      ),
      body: AsyncView<LeadDetail>(
        value: value,
        onRetry: () => ref.invalidate(leadDetailProvider(leadId)),
        data: (lead) => _LeadBody(rules: rules(lead)),
      ),
    );
  }

  List<Widget> _actions(BuildContext context, LeadRules rules) {
    final lead = rules.lead;
    return [
      if (rules.canWork)
        IconButton(
          tooltip: context.t('Edit'),
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => showSheet(context, LeadEditSheet(lead: lead)),
        ),
      if (rules.canWork || rules.canSendToPool)
        WriteBuilder(
          builder: (context, run) => PopupMenuButton<String>(
            enabled: run != null,
            tooltip: context.t('More actions'),
            onSelected: (choice) => switch (choice) {
              'task' => _addTask(context),
              'note' => _addNote(context),
              'pool' => _sendToPool(context, run!),
              _ => _trash(context, run!, lead.name),
            },
            itemBuilder: (_) => [
              if (rules.canWork)
                PopupMenuItem(
                  value: 'task',
                  child: Text(context.t('Add Task')),
                ),
              if (rules.canWork)
                PopupMenuItem(
                  value: 'note',
                  child: Text(context.t('Add Note')),
                ),
              if (rules.canSendToPool)
                PopupMenuItem(
                  value: 'pool',
                  child: Text(context.t('Back to Pool')),
                ),
              if (rules.canWork)
                PopupMenuItem(
                  value: 'trash',
                  child: Text(context.t('Move to trash')),
                ),
            ],
          ),
        ),
    ];
  }

  Future<void> _addTask(BuildContext context) {
    final container = ProviderScope.containerOf(context, listen: false);
    return showSheet(
      context,
      CreateTaskSheet(
        leadId: leadId,
        onCreated: () => reloadLead(container, leadId),
      ),
    );
  }

  Future<void> _addNote(BuildContext context) => showSheet(
    context,
    Consumer(
      builder: (sheet, ref, _) => AddNoteSheet(
        save: (content) =>
            ref.read(leadRepositoryProvider).addNote(leadId, content),
        onAdded: () => reloadLead(
          ProviderScope.containerOf(context, listen: false),
          leadId,
        ),
      ),
    ),
  );

  Future<void> _sendToPool(BuildContext context, WriteRunner run) async {
    final yes = await confirmAction(
      context,
      title: context.t('Back to Pool'),
      message: context.t(
        'Send this lead back to the pool? Anyone on the team can then claim it.',
      ),
      confirm: context.t('Back to Pool'),
    );
    if (!yes || !context.mounted) return;
    await run(
      () => changeLead(context, leadId, (leads) => leads.release(leadId)),
      success: 'Lead sent back to the pool',
    );
  }

  Future<void> _trash(
    BuildContext context,
    WriteRunner run,
    String name,
  ) async {
    final yes = await confirmAction(
      context,
      title: context.t('Move to trash'),
      message: context.t(
        'Move {name} to the trash? A manager or the MD can restore it.',
        {'name': name},
      ),
      confirm: context.t('Move to trash'),
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    final router = GoRouter.of(context);
    await run(
      () => container.read(leadRepositoryProvider).moveToTrash(leadId),
      success: 'Lead moved to trash',
      onSuccess: () {
        router.canPop() ? router.pop() : router.go('/leads');
        container.read(leadsRevisionProvider.notifier).bump();
      },
    );
  }
}

class _LeadBody extends ConsumerWidget {
  const _LeadBody({required this.rules});

  final LeadRules rules;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = rules.lead;
    final parent = ActivityParent.lead(lead.id);
    final score = lead.score;
    final container = ProviderScope.containerOf(context, listen: false);
    return RefreshIndicator(
      onRefresh: () async => reloadLead(container, lead.id),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        children: [
          Text(lead.name, style: Theme.of(context).textTheme.headlineSmall),
          if (lead.company != null && lead.company!.isNotEmpty)
            MutedText(lead.company!),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              LeadStatusBadge(lead.status),
              if (lead.isOpen)
                MutedText(
                  context.t('Open to Anyone'),
                  color: context.desk.warning,
                ),
              if (score != null) ScoreBadge(score: score),
            ],
          ),
          const SizedBox(height: 8),
          _LeadButtons(rules: rules),
          const SizedBox(height: 8),
          SectionCard(
            title: 'Lead Overview',
            child: Column(
              children: [
                InfoRow(
                  icon: Icons.tag,
                  label: 'Lead ID',
                  value: '#${lead.id}',
                ),
                InfoRow(
                  icon: Icons.email_outlined,
                  label: 'Email',
                  value: lead.email,
                ),
                InfoRow(
                  icon: Icons.phone_outlined,
                  label: 'Phone',
                  value: lead.phone,
                ),
                InfoRow(
                  icon: Icons.source_outlined,
                  label: 'Source',
                  value: lead.source,
                ),
                InfoRow(
                  icon: Icons.category_outlined,
                  label: 'Service Interested In',
                  value: lead.serviceType,
                ),
                if (lead.website != null && lead.website!.isNotEmpty)
                  InfoRow(
                    icon: Icons.language,
                    label: 'Website',
                    value: lead.website,
                  ),
                if (lead.industry != null && lead.industry!.isNotEmpty)
                  InfoRow(
                    icon: Icons.factory_outlined,
                    label: 'Industry',
                    value: lead.industry,
                  ),
                if (lead.linkedinUrl != null && lead.linkedinUrl!.isNotEmpty)
                  InkWell(
                    onTap: () => runWrite(context, () async {
                      final url = Uri.tryParse(lead.linkedinUrl!);
                      if (url == null ||
                          !await launchUrl(
                            url,
                            mode: LaunchMode.externalApplication,
                          )) {
                        throw const ApiException(
                          message: 'Could not open the link',
                        );
                      }
                    }),
                    child: InfoRow(
                      icon: Icons.link,
                      label: 'LinkedIn',
                      value: lead.linkedinUrl,
                    ),
                  ),
                InfoRow(
                  icon: Icons.person_outline,
                  label: 'Assignee',
                  value: lead.isOpen
                      ? context.t('Open to Anyone')
                      : lead.assigneeName,
                ),
                InfoRow(
                  icon: Icons.calendar_today_outlined,
                  label: 'Created',
                  value: formatDate(lead.createdAt),
                ),
              ],
            ),
          ),
          CustomValuesSection(
            entity: 'lead',
            values: lead.customFields,
            canEdit: rules.canWork && rules.isActive,
            save: (context, values) => changeLead(
              context,
              lead.id,
              (leads) => leads.updateLead(lead.id, {'custom_fields': values}),
            ),
          ),
          if (rules.canWork) DuplicatesSection(lead: lead),
          LeadTasksSection(rules: rules),
          LeadNotesSection(rules: rules),
          if (rules.canWork) LeadTagsSection(lead: lead),
          LeadScoreSection(leadId: lead.id),
          if (rules.canWork) ...[
            SoftphoneCallButton(
              leadId: lead.id,
              toPhone: lead.phone,
              label: lead.name,
              onPlaced: () => reloadLead(container, lead.id),
            ),
            CallsPanel(parent: parent, canLog: true),
            MeetingsPanel(parent: parent, canSchedule: true),
            EmailPanel(parent: parent, toEmail: lead.email),
            WhatsAppPanel(parent: parent, phone: lead.phone),
            DocumentsSection(owner: (type: 'lead', id: lead.id)),
          ],
          TimelinePanel(parent: parent),
          if (canHandlePersonalData(rules.role))
            PrivacySection(
              kind: 'leads',
              id: lead.id,
              name: lead.name,
              onErased: () => reloadLead(
                ProviderScope.containerOf(context, listen: false),
                lead.id,
              ),
            ),
        ],
      ),
    );
  }
}

class _LeadButtons extends ConsumerWidget {
  const _LeadButtons({required this.rules});

  final LeadRules rules;

  Future<void> _convert(BuildContext context, WriteRunner run) async {
    final lead = rules.lead;
    var message = context.t('Convert this lead to a formal client?');
    if (lead.isOpen) {
      message =
          '$message ${context.t('Nobody owns this lead, so it will be assigned to you.')}';
    }
    final yes = await confirmAction(
      context,
      title: context.t('Convert to Client'),
      message: message,
      confirm: context.t('Convert'),
    );
    if (!yes || !context.mounted) return;
    final router = GoRouter.of(context);
    int? clientId;
    await run(
      () => changeLead(context, lead.id, (leads) async {
        clientId = await leads.convert(lead.id);
      }),
      success: 'Converted successfully!',
      onSuccess: () => router.push('/clients/$clientId'),
    );
  }

  Future<void> _createClient(BuildContext context, WriteRunner run) => run(
    () => changeLead(
      context,
      rules.lead.id,
      (leads) => leads.convert(rules.lead.id),
    ),
    success: 'Client record created',
  );

  Future<void> _setStatus(
    BuildContext context,
    WriteRunner run,
    String status,
  ) => run(
    () => changeLead(
      context,
      rules.lead.id,
      (leads) => leads.updateLead(rules.lead.id, {'status': status}),
    ),
    success: 'Status updated',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lead = rules.lead;
    final digits = lead.phone?.replaceAll(RegExp(r'\D'), '') ?? '';
    final clientId = lead.convertedClientId;
    return WriteBuilder(
      builder: (context, run) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (rules.canWork && lead.enrichedAt != null)
            Chip(label: Text(context.t('Enriched'))),
          if (rules.canWork && lead.enrichedAt == null)
            OutlinedButton.icon(
              onPressed: run == null
                  ? null
                  : () {
                      final tools = ref.read(recordToolsRepositoryProvider);
                      run(
                        () => changeLead(
                          context,
                          lead.id,
                          (_) => tools.enrichLead(lead.id),
                        ),
                        success: 'Company details filled',
                      );
                    },
              icon: const Icon(Icons.auto_fix_high_outlined),
              label: Text(context.t('Fill from domain')),
            ),
          if (rules.canClaim)
            FilledButton.icon(
              onPressed: run == null
                  ? null
                  : () => run(
                      () => changeLead(
                        context,
                        lead.id,
                        (leads) => leads.claim(lead.id),
                      ),
                      success: 'Lead claimed.',
                    ),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text(context.t('Claim')),
            ),
          if (rules.canReassign)
            OutlinedButton.icon(
              onPressed: () {
                final container = ProviderScope.containerOf(
                  context,
                  listen: false,
                );
                showDialog<void>(
                  context: context,
                  builder: (_) => AssignLeadDialog(
                    leadId: lead.id,
                    leadName: lead.name,
                    currentOwnerId: lead.assignedToId,
                    onlyIfUnassigned: lead.isOpen,
                    onAttempted: () => reloadLead(container, lead.id),
                  ),
                );
              },
              icon: const Icon(Icons.swap_horiz),
              label: Text(context.t(lead.isOpen ? 'Assign' : 'Reassign')),
            ),
          if (rules.canConvert)
            FilledButton.icon(
              onPressed: run == null ? null : () => _convert(context, run),
              icon: const Icon(Icons.how_to_reg_outlined),
              label: Text(context.t('Convert to Client')),
            ),
          if (rules.needsClientRecord)
            FilledButton(
              onPressed: run == null ? null : () => _createClient(context, run),
              child: Text(context.t('Create client record')),
            ),
          if (rules.isConverted && clientId != null)
            FilledButton(
              onPressed: () => context.push('/clients/$clientId'),
              child: Text(context.t('Open client profile')),
            ),
          if (rules.canMarkLost)
            OutlinedButton(
              onPressed: run == null
                  ? null
                  : () => _setStatus(context, run, 'Lost'),
              child: Text(context.t('Mark as lost')),
            ),
          if (rules.canReopen)
            FilledButton(
              onPressed: run == null
                  ? null
                  : () => _setStatus(context, run, 'Active'),
              child: Text(context.t('Reopen Lead')),
            ),
          if (rules.canWork)
            OutlinedButton.icon(
              onPressed: () => context.push(
                Uri(
                  path: '/conversations/thread',
                  queryParameters: {
                    'leadId': '${lead.id}',
                    'name': lead.name,
                    if (digits.isNotEmpty) 'phone': lead.phone!,
                  },
                ).toString(),
              ),
              icon: const Icon(Icons.forum_outlined),
              label: Text(context.t('Messages')),
            ),
          if (rules.canWork && digits.isNotEmpty)
            OutlinedButton.icon(
              onPressed: () => runWrite(context, () async {
                final opened = await launchUrl(
                  Uri.parse('https://wa.me/$digits'),
                  mode: LaunchMode.externalApplication,
                );
                if (!opened) {
                  throw const ApiException(message: 'Could not open WhatsApp');
                }
              }),
              icon: const Icon(Icons.chat_outlined),
              label: Text(context.t('WhatsApp')),
            ),
        ],
      ),
    );
  }
}
