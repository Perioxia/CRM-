import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/constants/app_constants.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/whatsapp_thread.dart';
import 'package:perioxia_crm/data/repositories/whatsapp_repository.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/conversations/providers/conversations_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:url_launcher/url_launcher.dart';

/// The number wa.me needs, with the same country code rule as the server.
String whatsAppNumber(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 10) return '91$digits';
  if (digits.length == 11 && digits.startsWith('0')) {
    return '91${digits.substring(1)}';
  }
  return digits;
}

class ConversationThreadScreen extends ConsumerStatefulWidget {
  final int? leadId;
  final int? clientId;
  final String title;
  final String? phone;

  const ConversationThreadScreen({
    super.key,
    this.leadId,
    this.clientId,
    required this.title,
    this.phone,
  });

  @override
  ConsumerState<ConversationThreadScreen> createState() =>
      _ConversationThreadScreenState();
}

class _ConversationThreadScreenState
    extends ConsumerState<ConversationThreadScreen> {
  final _body = TextEditingController();

  ThreadQuery get _query => (leadId: widget.leadId, clientId: widget.clientId);

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(threadMessagesProvider(_query));

  Future<void> _markRead(WhatsAppThreadMessages thread) async {
    if (!thread.items.any((m) => m.isInbound && m.readAt == null)) return;
    try {
      await ref
          .read(whatsAppRepositoryProvider)
          .markRead(leadId: widget.leadId, clientId: widget.clientId);
    } catch (error) {
      // The badge stays until the thread is opened again.
      debugPrint('Marking the thread read failed: ${error.runtimeType}');
    }
  }

  Future<void> _attach() async {
    final picked = await FilePicker.pickFile();
    if (picked == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final sent = context.t('Message sent');
    final container = ProviderScope.containerOf(context, listen: false);
    final repository = ref.read(whatsAppRepositoryProvider);
    try {
      await repository.sendMedia(
        name: picked.name,
        bytes: await picked.readAsBytes(),
        caption: _body.text.trim(),
        leadId: widget.leadId,
        clientId: widget.clientId,
      );
      if (mounted) _body.clear();
      messenger.showSnackBar(SnackBar(content: Text(sent)));
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorMessage(error))));
    } finally {
      container.read(activityRevisionProvider.notifier).bump();
      if (mounted) _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(threadMessagesProvider(_query), (_, next) {
      if (next case AsyncData(:final value)) _markRead(value);
    });
    final number = whatsAppNumber(widget.phone ?? '');
    final templates = ref.watch(whatsAppTemplatesProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(widget.title), overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            tooltip: context.t('Refresh'),
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
          if (number.isNotEmpty)
            IconButton(
              tooltip: context.t('Open WhatsApp'),
              onPressed: () => _openWhatsApp(number),
              icon: const Icon(Icons.open_in_new),
            ),
        ],
      ),
      body: AsyncView<WhatsAppThreadMessages>(
        value: ref.watch(threadMessagesProvider(_query)),
        onRetry: _reload,
        data: (thread) {
          final names = templates.when(
            data: (list) => {for (final t in list) t.id: t.name},
            loading: () => const <int, String>{},
            // The reply area shows the failure and offers a retry.
            error: (_, _) => const <int, String>{},
          );
          return Column(
            children: [
              _SessionBanner(thread: thread),
              Expanded(
                child: thread.items.isEmpty
                    ? Center(child: Text(context.t('No messages yet')))
                    : ListView.builder(
                        reverse: true,
                        padding: const EdgeInsets.all(16),
                        itemCount: thread.items.length,
                        itemBuilder: (context, index) => _Bubble(
                          message: thread.items[index],
                          templateName: names[thread.items[index].templateId],
                        ),
                      ),
              ),
              SafeArea(top: false, child: _actions(context, thread, templates)),
            ],
          );
        },
      ),
    );
  }

  Widget _actions(
    BuildContext context,
    WhatsAppThreadMessages thread,
    AsyncValue<List<WhatsAppTemplate>> templates,
  ) {
    final leadId = widget.leadId;
    final note = leadId == null && widget.clientId == null
        ? 'There is no lead to reply on.'
        : (widget.phone ?? '').isEmpty
        ? 'There is no phone number to reply to.'
        : null;
    if (note != null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          context.t(note),
          textAlign: TextAlign.center,
          style: TextStyle(color: context.desk.textMuted),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          templates.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => TextButton.icon(
              onPressed: () => ref.invalidate(whatsAppTemplatesProvider),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(context.t('Could not load templates. Retry')),
            ),
            data: (list) {
              if (list.isNotEmpty) {
                return OutlinedButton.icon(
                  onPressed: () => _sendTemplate(list),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: Text(context.t('Send template')),
                );
              }
              final role = appRoleOf(ref.watch(authProvider).user);
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    context.t(
                      'No WhatsApp templates yet. An admin can add them in Settings → WhatsApp.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.desk.textMuted,
                    ),
                  ),
                  if (canAccess('/settings/whatsapp', role))
                    TextButton(
                      onPressed: () => context.push('/settings/whatsapp'),
                      child: Text(context.t('Open WhatsApp settings')),
                    ),
                ],
              );
            },
          ),
          if (thread.sessionOpen) ...[
            const SizedBox(height: 6),
            WriteBuilder(
              builder: (context, run) => Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: context.t('Attach a file'),
                    onPressed: run == null ? null : _attach,
                    icon: const Icon(Icons.attach_file),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _body,
                      minLines: 1,
                      maxLines: 4,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        hintText: context.t(
                          'Reply in the 24-hour session window',
                        ),
                        isDense: true,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.t('Send'),
                    onPressed: run == null || _body.text.trim().isEmpty
                        ? null
                        : () {
                            final container = ProviderScope.containerOf(
                              context,
                              listen: false,
                            );
                            run(
                              () => ref
                                  .read(whatsAppRepositoryProvider)
                                  .sendSession(
                                    body: _body.text.trim(),
                                    leadId: leadId,
                                    clientId: widget.clientId,
                                  ),
                              onSuccess: _body.clear,
                            ).then((_) {
                              // A refused send is still recorded in the history.
                              container
                                  .read(activityRevisionProvider.notifier)
                                  .bump();
                              if (mounted) _reload();
                            });
                          },
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _sendTemplate(List<WhatsAppTemplate> templates) async {
    final container = ProviderScope.containerOf(context, listen: false);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: WriteBuilder(
          builder: (context, run) => ListView(
            shrinkWrap: true,
            children: [
              for (final template in templates)
                ListTile(
                  enabled: run != null,
                  title: Text(template.name),
                  subtitle: template.body == null ? null : Text(template.body!),
                  trailing: const Icon(Icons.send, size: 18),
                  onTap: run == null
                      ? null
                      : () => run(
                          () async {
                            try {
                              await ref
                                  .read(whatsAppRepositoryProvider)
                                  .sendTemplate(
                                    templateId: template.id,
                                    leadId: widget.leadId,
                                    clientId: widget.clientId,
                                  );
                            } finally {
                              container
                                  .read(activityRevisionProvider.notifier)
                                  .bump();
                            }
                          },
                          success: 'Template sent',
                          onSuccess: () => Navigator.pop(sheet),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) _reload();
  }

  Future<void> _openWhatsApp(String number) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.t('Could not open WhatsApp');
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://wa.me/$number'),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('Opening WhatsApp failed: ${error.runtimeType}');
    }
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}

class _SessionBanner extends StatelessWidget {
  const _SessionBanner({required this.thread});

  final WhatsAppThreadMessages thread;

  @override
  Widget build(BuildContext context) {
    final until = thread.sessionExpiresAt;
    return Material(
      color: context.desk.surfaceElevated,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(
              thread.sessionOpen ? Icons.lock_open : Icons.lock_clock_outlined,
              size: 16,
              color: context.desk.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                thread.sessionOpen
                    ? context.t('Reply window open until {time}', {
                        'time': formatDateTime(until),
                      })
                    : context.t(
                        'The 24-hour reply window is closed. Send a template to reach this person.',
                      ),
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.message, this.templateName});

  final WhatsAppChatMessage message;
  final String? templateName;

  @override
  Widget build(BuildContext context) {
    final body = message.body?.trim() ?? '';
    final media = message.mediaUrl;
    final text = body.isNotEmpty || media != null
        ? body
        : message.templateId == null
        ? '—'
        : templateName == null
        ? context.t('Template message')
        : '${context.t('Template')}: $templateName';
    return Align(
      alignment: message.isInbound
          ? Alignment.centerLeft
          : Alignment.centerRight,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: message.isInbound
              ? context.desk.surface
              : context.desk.accentSubtle,
          border: Border.all(color: context.desk.border),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (media != null)
              WhatsAppAttachment(url: media, name: message.mediaName),
            if (text.isNotEmpty) Text(text),
            if (message.failed)
              Text(
                '${context.t('Not sent')}${message.error == null ? '' : ' — ${message.error}'}',
                style: TextStyle(fontSize: 12, color: context.desk.error),
              ),
            Text(
              [
                if (!message.isInbound && !message.failed)
                  context.t(_statusLabel(message.status)),
                formatDateTime(message.createdAt),
              ].join(' · '),
              style: TextStyle(fontSize: 10, color: context.desk.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

String _statusLabel(String status) => switch (status) {
  'delivered' => 'Delivered',
  'read' => 'Read',
  _ => 'Sent',
};

/// A photo or file on a WhatsApp message, opened outside the app.
class WhatsAppAttachment extends StatelessWidget {
  const WhatsAppAttachment({super.key, required this.url, this.name});

  final String url;
  final String? name;

  Future<void> _open(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.t('Could not open the file');
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse(AppConstants.apiBaseUrl).resolve(url),
        mode: LaunchMode.externalApplication,
      );
    } catch (error) {
      debugPrint('Opening an attachment failed: ${error.runtimeType}');
    }
    if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => _open(context),
    icon: const Icon(Icons.attach_file, size: 16),
    label: Text(name ?? context.t('Attachment')),
  );
}
