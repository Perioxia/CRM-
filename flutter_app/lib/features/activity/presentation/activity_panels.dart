import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_client.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/activity.dart';
import 'package:perioxia_crm/data/models/whatsapp_thread.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/data/repositories/whatsapp_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/activity_forms.dart';
import 'package:perioxia_crm/features/activity/presentation/email_compose.dart';
import 'package:perioxia_crm/features/activity/presentation/paged_section.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/features/conversations/presentation/conversation_thread_screen.dart';
import 'package:perioxia_crm/features/conversations/providers/conversations_provider.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// The most the email and WhatsApp endpoints return.
const _serverLimit = 100;

class _Entry extends StatelessWidget {
  const _Entry({
    required this.icon,
    required this.title,
    this.body,
    this.meta = const [],
    this.error,
    this.attachment,
  });

  final Widget? attachment;

  final IconData icon;
  final String title;
  final String? body;
  final List<String> meta;
  final String? error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: context.desk.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.labelLarge),
              ?attachment,
              if (body != null && body!.isNotEmpty) Text(body!),
              if (meta.isNotEmpty) MutedText(meta.join(' · ')),
              if (error != null && error!.isNotEmpty)
                MutedText(error!, color: context.desk.error),
            ],
          ),
        ),
      ],
    ),
  );
}

class TimelinePanel extends ConsumerWidget {
  const TimelinePanel({super.key, required this.parent});

  final ActivityParent parent;

  static const _kinds = {
    'email': ('Email', Icons.email_outlined),
    'call': ('Call', Icons.call_outlined),
    'meeting': ('Meeting', Icons.event_outlined),
    'note': ('Note', Icons.note_outlined),
    'task': ('Task', Icons.task_alt),
    'follow_up': ('Follow-up', Icons.event_repeat_outlined),
    'whatsapp': ('WhatsApp', Icons.chat_outlined),
    'audit': ('Update', Icons.history),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
    title: 'Activity Timeline',
    child: PagedSection<TimelineEntry>(
      emptyText: 'No activity yet.',
      fetch: (skip, limit) =>
          ref.read(activityRepositoryProvider).timeline(parent, skip, limit),
      itemBuilder: (context, entry) {
        final kind = _kinds[entry.kind];
        return _Entry(
          icon: kind?.$2 ?? Icons.history,
          title: context.t(entry.title),
          body: entry.body,
          meta: [
            context.t(kind?.$1 ?? entry.kind),
            formatDateTime(entry.occurredAt),
          ],
        );
      },
    ),
  );
}

class CallsPanel extends ConsumerWidget {
  const CallsPanel({super.key, required this.parent, required this.canLog});

  final ActivityParent parent;
  final bool canLog;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExpandCard(
    title: 'Calls',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canLog)
          OutlinedButton.icon(
            onPressed: () => showSheet(context, LogCallSheet(parent: parent)),
            icon: const Icon(Icons.add_call),
            label: Text(context.t('Log call')),
          ),
        PagedSection<CallEntry>(
          emptyText: 'No calls logged yet.',
          fetch: (skip, limit) =>
              ref.read(activityRepositoryProvider).calls(parent, skip, limit),
          itemBuilder: (context, call) => _Entry(
            icon: call.direction == 'inbound'
                ? Icons.call_received
                : Icons.call_made,
            title: context.t(
              call.direction == 'inbound' ? 'Inbound call' : 'Outbound call',
            ),
            body: call.notes,
            meta: [
              if (call.outcome != null && call.outcome!.isNotEmpty)
                call.outcome!,
              if (call.durationSeconds != null)
                context.t('{count} sec', {'count': call.durationSeconds}),
              formatDateTime(call.loggedAt),
            ],
          ),
        ),
      ],
    ),
  );
}

class MeetingsPanel extends ConsumerWidget {
  const MeetingsPanel({
    super.key,
    required this.parent,
    required this.canSchedule,
  });

  final ActivityParent parent;
  final bool canSchedule;

  static const _statuses = {
    'scheduled': 'Scheduled',
    'completed': 'Completed',
    'cancelled': 'Cancelled',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExpandCard(
    title: 'Meetings',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canSchedule)
          OutlinedButton.icon(
            onPressed: () =>
                showSheet(context, ScheduleMeetingSheet(parent: parent)),
            icon: const Icon(Icons.event_outlined),
            label: Text(context.t('Schedule meeting')),
          ),
        PagedSection<Meeting>(
          emptyText: 'No meetings yet.',
          fetch: (skip, limit) => ref
              .read(activityRepositoryProvider)
              .meetings(parent, skip, limit),
          itemBuilder: (context, meeting) => _Entry(
            icon: Icons.event_outlined,
            title: meeting.subject,
            body: meeting.location,
            meta: [
              context.t(_statuses[meeting.status] ?? meeting.status),
              formatDateTime(meeting.startsAt),
            ],
          ),
        ),
      ],
    ),
  );
}

class EmailPanel extends ConsumerWidget {
  const EmailPanel({super.key, required this.parent, this.toEmail});

  final ActivityParent parent;

  /// The record's address, offered when writing to it.
  final String? toEmail;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExpandCard(
    title: 'Email',
    child: Consumer(
      builder: (context, ref, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: () => showSheet(
              context,
              SendEmailSheet(parent: parent, toEmail: toEmail),
            ),
            icon: const Icon(Icons.send_outlined),
            label: Text(context.t('Send email')),
          ),
          AsyncView<List<EmailEntry>>(
            value: ref.watch(emailsProvider(parent)),
            onRetry: () => ref.invalidate(emailsProvider(parent)),
            isEmpty: (rows) => rows.isEmpty,
            emptyTitle: 'No emails logged yet.',
            emptyIcon: Icons.email_outlined,
            data: (rows) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final email in rows)
                  _Entry(
                    icon: email.direction == 'inbound'
                        ? Icons.call_received
                        : Icons.call_made,
                    title: email.subject ?? context.t('(no subject)'),
                    body: email.body,
                    meta: [
                      ?email.status,
                      ?email.fromEmail,
                      formatDateTime(email.createdAt),
                    ],
                  ),
                if (rows.length >= _serverLimit)
                  MutedText(context.t('Showing the latest 100.')),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class WhatsAppPanel extends ConsumerWidget {
  const WhatsAppPanel({super.key, required this.parent, this.phone});

  final ActivityParent parent;
  final String? phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExpandCard(
    title: 'WhatsApp',
    child: Consumer(
      builder: (context, ref, _) =>
          AsyncView<({List<WhatsAppEntry> items, bool sessionOpen})>(
            value: ref.watch(whatsAppProvider(parent)),
            onRetry: () => ref.invalidate(whatsAppProvider(parent)),
            data: (thread) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (parent.type == 'lead')
                  _WhatsAppCompose(
                    parent: parent,
                    phone: phone,
                    sessionOpen: thread.sessionOpen,
                  )
                else if (thread.sessionOpen)
                  MutedText(
                    context.t('The 24-hour reply window is open.'),
                    color: context.desk.success,
                  ),
                if (thread.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: MutedText(context.t('No WhatsApp messages yet.')),
                  )
                else ...[
                  for (final message in thread.items)
                    _Entry(
                      icon: message.direction == 'inbound'
                          ? Icons.call_received
                          : Icons.call_made,
                      title: message.direction == 'inbound'
                          ? context.t('Received')
                          : '${context.t('Sent')} ${message.toPhone ?? ''}',
                      body: message.body,
                      meta: [
                        ?message.status,
                        formatDateTime(message.createdAt),
                      ],
                      error: message.error,
                      attachment: message.mediaUrl == null
                          ? null
                          : WhatsAppAttachment(
                              url: message.mediaUrl!,
                              name: message.mediaName,
                            ),
                    ),
                  if (thread.items.length >= _serverLimit)
                    MutedText(context.t('Showing the latest 100.')),
                ],
              ],
            ),
          ),
    ),
  );
}

final _templateVarPattern = RegExp(r'\{\{\s*([^}\s]+)\s*\}\}');

List<String> _templateVariables(String? body) {
  if (body == null || body.isEmpty) return const [];
  final seen = <String>{};
  return [
    for (final match in _templateVarPattern.allMatches(body))
      if (seen.add(match.group(1)!)) match.group(1)!,
  ];
}

class _WhatsAppCompose extends ConsumerStatefulWidget {
  const _WhatsAppCompose({
    required this.parent,
    required this.sessionOpen,
    this.phone,
  });

  final ActivityParent parent;
  final String? phone;
  final bool sessionOpen;

  @override
  ConsumerState<_WhatsAppCompose> createState() => _WhatsAppComposeState();
}

class _WhatsAppComposeState extends ConsumerState<_WhatsAppCompose> {
  final _sessionBody = TextEditingController();
  final _varControllers = <String, TextEditingController>{};
  int? _templateId;
  List<String> _varKeys = const [];
  bool _sendingTemplate = false;
  bool _sendingSession = false;
  String? _error;

  bool get _missingPhone =>
      widget.phone != null && widget.phone!.trim().isEmpty;

  @override
  void dispose() {
    _sessionBody.dispose();
    _disposeVars();
    super.dispose();
  }

  void _disposeVars() {
    for (final controller in _varControllers.values) {
      controller.dispose();
    }
    _varControllers.clear();
  }

  void _selectTemplate(List<WhatsAppTemplate> templates, int? id) {
    final selected = templates.where((t) => t.id == id).firstOrNull;
    final keys = _templateVariables(selected?.body);
    _disposeVars();
    for (final key in keys) {
      _varControllers[key] = TextEditingController();
    }
    setState(() {
      _templateId = id;
      _varKeys = keys;
      _error = null;
    });
  }

  void _refresh() {
    ref.invalidate(whatsAppProvider(widget.parent));
    ref.invalidate(
      threadMessagesProvider((leadId: widget.parent.id, clientId: null)),
    );
    ref.read(activityRevisionProvider.notifier).bump();
  }

  Future<void> _sendTemplate() async {
    final templateId = _templateId;
    if (templateId == null || _sendingTemplate || _missingPhone) return;
    final leadId = widget.parent.id;
    final values = [
      for (final key in _varKeys) _varControllers[key]!.text.trim(),
    ];
    final hasParams = values.any((value) => value.isNotEmpty);
    final messenger = ScaffoldMessenger.of(context);
    final success = context.t('Template sent');

    setState(() {
      _sendingTemplate = true;
      _error = null;
    });
    try {
      if (hasParams) {
        final response = await ref
            .read(apiClientProvider)
            .post<dynamic>(
              '/api/whatsapp/send',
              data: {
                'lead_id': leadId,
                'template_id': templateId,
                'params': values,
              },
            );
        final message = WhatsAppChatMessage.fromJson(
          response.data as Map<String, dynamic>,
        );
        if (message.failed) {
          throw ApiException(
            message: message.error ?? 'WhatsApp did not accept the message',
          );
        }
      } else {
        await ref
            .read(whatsAppRepositoryProvider)
            .sendTemplate(templateId: templateId, leadId: leadId);
      }
      for (final controller in _varControllers.values) {
        controller.clear();
      }
      messenger.showSnackBar(SnackBar(content: Text(success)));
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      _refresh();
      if (mounted) setState(() => _sendingTemplate = false);
    }
  }

  Future<void> _sendSession() async {
    final body = _sessionBody.text.trim();
    if (body.isEmpty || _sendingSession || _missingPhone) return;
    final messenger = ScaffoldMessenger.of(context);
    final success = context.t('Message sent');

    setState(() {
      _sendingSession = true;
      _error = null;
    });
    try {
      await ref
          .read(whatsAppRepositoryProvider)
          .sendSession(body: body, leadId: widget.parent.id);
      _sessionBody.clear();
      messenger.showSnackBar(SnackBar(content: Text(success)));
    } catch (error) {
      if (mounted) setState(() => _error = errorMessage(error));
    } finally {
      _refresh();
      if (mounted) setState(() => _sendingSession = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(whatsAppTemplatesProvider);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_missingPhone)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: MutedText(context.t('This lead has no phone number.')),
            ),
          templates.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton.icon(
              onPressed: () => ref.invalidate(whatsAppTemplatesProvider),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(context.t('Could not load templates. Retry')),
            ),
            data: (list) {
              if (list.isEmpty) {
                return MutedText(
                  context.t(
                    'No WhatsApp templates yet. An admin can add them in Settings → WhatsApp.',
                  ),
                );
              }
              final activeId = list.any((t) => t.id == _templateId)
                  ? _templateId
                  : null;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int?>(
                    initialValue: activeId,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: context.t('Template'),
                      isDense: true,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(context.t('Select a template…')),
                      ),
                      for (final template in list)
                        DropdownMenuItem(
                          value: template.id,
                          child: Text(
                            template.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _sendingTemplate
                        ? null
                        : (id) => _selectTemplate(list, id),
                  ),
                  for (final key in _varKeys) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _varControllers[key],
                      decoration: InputDecoration(
                        labelText: context.t('Variable {key}', {'key': key}),
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      onPressed:
                          _sendingTemplate || _missingPhone || activeId == null
                          ? null
                          : _sendTemplate,
                      icon: _sendingTemplate
                          ? const SizedBox.square(
                              dimension: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.chat_outlined, size: 16),
                      label: Text(context.t('Send template')),
                    ),
                  ),
                ],
              );
            },
          ),
          if (widget.sessionOpen) ...[
            const SizedBox(height: 12),
            MutedText(
              context.t('The 24-hour reply window is open.'),
              color: context.desk.success,
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _sessionBody,
              minLines: 2,
              maxLines: 4,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.t('Reply in the 24-hour session window'),
                isDense: true,
              ),
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FilledButton.icon(
                onPressed:
                    _sendingSession ||
                        _missingPhone ||
                        _sessionBody.text.trim().isEmpty
                    ? null
                    : _sendSession,
                icon: _sendingSession
                    ? const SizedBox.square(
                        dimension: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send, size: 16),
                label: Text(context.t('Send session message')),
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            MutedText(context.t(_error!), color: context.desk.error),
          ],
        ],
      ),
    );
  }
}
