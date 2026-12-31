import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/activity.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/activity_forms.dart';
import 'package:perioxia_crm/features/activity/presentation/email_compose.dart';
import 'package:perioxia_crm/features/activity/presentation/paged_section.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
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
  });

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
  const WhatsAppPanel({super.key, required this.parent});

  final ActivityParent parent;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExpandCard(
    title: 'WhatsApp',
    child: Consumer(
      builder: (context, ref, _) =>
          AsyncView<({List<WhatsAppEntry> items, bool sessionOpen})>(
            value: ref.watch(whatsAppProvider(parent)),
            onRetry: () => ref.invalidate(whatsAppProvider(parent)),
            isEmpty: (thread) => thread.items.isEmpty,
            emptyTitle: 'No WhatsApp messages yet.',
            emptyIcon: Icons.chat_outlined,
            data: (thread) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (thread.sessionOpen)
                  MutedText(
                    context.t('The 24-hour reply window is open.'),
                    color: context.desk.success,
                  ),
                for (final message in thread.items)
                  _Entry(
                    icon: message.direction == 'inbound'
                        ? Icons.call_received
                        : Icons.call_made,
                    title: message.direction == 'inbound'
                        ? context.t('Received')
                        : '${context.t('Sent')} ${message.toPhone ?? ''}',
                    body: message.body,
                    meta: [?message.status, formatDateTime(message.createdAt)],
                    error: message.error,
                  ),
                if (thread.items.length >= _serverLimit)
                  MutedText(context.t('Showing the latest 100.')),
              ],
            ),
          ),
    ),
  );
}
