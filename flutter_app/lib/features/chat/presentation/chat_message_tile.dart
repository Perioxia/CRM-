import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';
import 'package:perioxia_crm/features/chat/chat_thread.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_attachment_viewer.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';

/// One row of a thread: a stored message or one still being sent.
class ChatEntry {
  ChatEntry({this.message, this.outgoing, required this.time});

  final ChatMessage? message;
  final OutgoingMessage? outgoing;
  final DateTime time;
  bool mine = false;

  /// Set when this is the first row of its day.
  bool newDay = false;
  String? senderName;
  bool showTime = true;

  /// Only on my newest message in a direct chat.
  bool? seen;

  String get key => message?.clientMsgId ?? outgoing!.clientMsgId;
}

const _runGap = Duration(minutes: 5);

/// Stored messages then waiting ones, with day breaks, names and times.
List<ChatEntry> chatEntries(
  ChatConversation chat,
  List<ChatMessage> messages,
  List<OutgoingMessage> outbox,
  int myId, {
  int? otherLastRead,
}) {
  final entries = [
    for (final message in messages)
      ChatEntry(message: message, time: message.createdAt)
        ..mine = message.senderId == myId,
    for (final waiting in outbox)
      ChatEntry(outgoing: waiting, time: waiting.createdAt)..mine = true,
  ];
  ChatEntry? previous;
  for (final entry in entries) {
    entry.newDay = previous == null || !isSameDay(previous.time, entry.time);
    final sender = entry.message?.senderId ?? myId;
    final sameRun =
        previous != null &&
        !entry.newDay &&
        (previous.message?.senderId ?? myId) == sender &&
        previous.message?.call == null &&
        entry.time.difference(previous.time) <= _runGap;
    if (sameRun) previous.showTime = false;
    if (chat.isTeam && !entry.mine && !sameRun) {
      entry.senderName = chat.memberName(sender) ?? '';
    }
    previous = entry;
  }
  if (!chat.isTeam && otherLastRead != null) {
    for (final entry in entries.reversed) {
      final message = entry.message;
      if (message == null || !entry.mine || message.call != null) continue;
      entry.seen = otherLastRead >= message.seq;
      break;
    }
  }
  return entries;
}

class ChatMessageTile extends ConsumerWidget {
  const ChatMessageTile({
    super.key,
    required this.entry,
    required this.service,
    required this.thread,
  });

  final ChatEntry entry;
  final ChatService service;
  final ChatThread thread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = entry.message;
    final call = message?.call;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entry.newDay) _DayBreak(day: entry.time),
        if (call != null)
          _CallEntry(call: call, time: entry.time, myId: service.myId)
        else
          _bubbleColumn(context, ref),
      ],
    );
  }

  Widget _bubbleColumn(BuildContext context, WidgetRef ref) {
    final message = entry.message;
    final waiting = entry.outgoing;
    final body = message?.body ?? waiting?.body ?? '';
    final attachment =
        message?.attachment ??
        (waiting?.file == null
            ? null
            : ChatAttachment(
                category: chatFileCategory(waiting!.file!.name),
                size: waiting.file!.size,
                filename: waiting.file!.name,
              ));
    final unavailable = message?.unavailable ?? false;
    final fill = entry.mine ? context.desk.accent : context.desk.surface;
    final ink = entry.mine
        ? context.desk.accentForeground
        : context.desk.textPrimary;
    final name = entry.senderName;
    return Align(
      alignment: entry.mine ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            crossAxisAlignment: entry.mine
                ? CrossAxisAlignment.end
                : CrossAxisAlignment.start,
            children: [
              if (name != null)
                Text(
                  name.isEmpty ? context.t('Teammate') : name,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.desk.textSecondary,
                  ),
                ),
              if (attachment != null)
                Opacity(
                  opacity: waiting?.failed ?? false ? 0.6 : 1,
                  child: waiting?.file != null && attachment.category == 'image'
                      ? _PendingImage(file: waiting!.file!)
                      : _Attachment(attachment: attachment, thread: thread),
                ),
              if (body.isNotEmpty || unavailable || attachment == null)
                Opacity(
                  opacity: waiting?.failed ?? false ? 0.6 : 1,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(16),
                      border: entry.mine
                          ? null
                          : Border.all(color: context.desk.border),
                    ),
                    child: Text(
                      unavailable ? context.t('Message unavailable') : body,
                      style: TextStyle(
                        fontSize: 15,
                        color: ink,
                        fontStyle: unavailable ? FontStyle.italic : null,
                      ),
                    ),
                  ),
                ),
              _footer(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final style = TextStyle(fontSize: 11, color: context.desk.textMuted);
    final waiting = entry.outgoing;
    if (waiting != null) {
      final conversationId = thread.conversationId;
      if (waiting.failed) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${context.t('Not sent')} · ${context.t(waiting.error!)}',
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 12, color: context.desk.error),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              children: [
                TextButton(
                  onPressed: () => service.discard(conversationId, waiting),
                  child: Text(context.t('Discard')),
                ),
                TextButton(
                  onPressed: () => service.retry(conversationId, waiting),
                  child: Text(context.t('Retry')),
                ),
              ],
            ),
          ],
        );
      }
      if (waiting.file != null) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                '${context.t('Uploading…')} ${(waiting.progress * 100).round()}%',
                style: style,
              ),
            ),
            TextButton(
              onPressed: () => service.discard(conversationId, waiting),
              child: Text(context.t('Cancel')),
            ),
          ],
        );
      }
      return Text(context.t('Sending…'), style: style);
    }
    if (!entry.showTime && entry.seen == null) return const SizedBox.shrink();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(chatTimeLabel(entry.time), style: style),
        if (entry.seen == true) ...[
          const SizedBox(width: 4),
          Icon(Icons.done_all, size: 13, color: context.desk.accent),
          const SizedBox(width: 2),
          Text(
            context.t('Seen'),
            style: TextStyle(fontSize: 11, color: context.desk.accent),
          ),
        ] else if (entry.seen == false) ...[
          const SizedBox(width: 4),
          Icon(
            Icons.done,
            size: 13,
            color: context.desk.textMuted,
            semanticLabel: context.t('Sent'),
          ),
        ],
      ],
    );
  }
}

class _DayBreak extends StatelessWidget {
  const _DayBreak({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Text(
      context.t(chatDayLabel(day)),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: context.desk.textMuted,
      ),
    ),
  );
}

class _CallEntry extends StatelessWidget {
  const _CallEntry({
    required this.call,
    required this.time,
    required this.myId,
  });

  final ChatCall call;
  final DateTime time;
  final int myId;

  @override
  Widget build(BuildContext context) {
    final label = chatCallLabel(call, myId);
    final color = label.missed ? context.desk.error : context.desk.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text.rich(
        TextSpan(
          children: [
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  label.missed
                      ? Icons.phone_missed
                      : label.outgoing
                      ? Icons.phone_forwarded
                      : Icons.phone_callback,
                  size: 13,
                  color: color,
                ),
              ),
            ),
            TextSpan(
              text: [
                context.t(label.text),
                ?label.duration,
                chatTimeLabel(time),
              ].join(' · '),
            ),
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: color),
      ),
    );
  }
}

class _Attachment extends ConsumerWidget {
  const _Attachment({required this.attachment, required this.thread});

  final ChatAttachment attachment;
  final ChatThread thread;

  bool get _viewable =>
      const {'image', 'video', 'audio'}.contains(attachment.category);

  /// Photos, video and audio open in the app; documents in the phone's apps.
  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final failed = context.t('Could not open the file');
    final title =
        attachment.filename ??
        context.t(chatAttachmentLabel(attachment.category));
    final opener = ref.read(chatUrlOpenerProvider);
    final url = await thread.freshUrl(attachment);
    if (url != null && _viewable) {
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ChatAttachmentViewer(
            url: chatFileUri(url),
            category: attachment.category,
            title: title,
          ),
        ),
      );
      return;
    }
    var opened = false;
    if (url != null) {
      try {
        opened = await opener(chatFileUri(url));
      } catch (error) {
        debugPrint('Opening an attachment failed: ${error.runtimeType}');
      }
    }
    if (!opened) {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = attachment.url;
    if (attachment.category != 'image' || url == null) {
      return _card(context, ref);
    }
    return Semantics(
      button: true,
      label: context.t('Open full size'),
      child: GestureDetector(
        onTap: () => _open(context, ref),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, minHeight: 48),
            child: Image.network(
              chatFileUri(url).toString(),
              fit: BoxFit.contain,
              semanticLabel: attachment.filename ?? context.t('Photo'),
              errorBuilder: (context, _, _) {
                final id = attachment.id;
                if (id != null) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => thread.onBrokenAttachment(id),
                  );
                }
                return _card(context, ref, note: 'File unavailable');
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, {String? note}) {
    final icon = switch (attachment.category) {
      'image' => Icons.image_outlined,
      'video' => Icons.movie_outlined,
      'audio' => Icons.audiotrack_outlined,
      _ => Icons.description_outlined,
    };
    final canOpen = attachment.url != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        leading: Icon(icon, color: context.desk.accent),
        title: Text(
          attachment.filename ??
              context.t(chatAttachmentLabel(attachment.category)),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          note == null ? formatBytes(attachment.size) : context.t(note),
        ),
        trailing: canOpen
            ? Icon(
                attachment.category == 'video' || attachment.category == 'audio'
                    ? Icons.play_circle_outline
                    : Icons.open_in_new,
                size: 18,
              )
            : null,
        onTap: canOpen ? () => _open(context, ref) : null,
      ),
    );
  }
}

/// A photo that is still uploading, read from the phone.
class _PendingImage extends StatefulWidget {
  const _PendingImage({required this.file});

  final ChatUpload file;

  @override
  State<_PendingImage> createState() => _PendingImageState();
}

class _PendingImageState extends State<_PendingImage> {
  late final Future<Uint8List> _bytes = widget.file
      .open()
      .fold(BytesBuilder(), (all, chunk) => all..add(chunk))
      .then((all) => all.takeBytes());

  @override
  Widget build(BuildContext context) {
    final name = Card(
      margin: const EdgeInsets.only(bottom: 2),
      child: ListTile(
        leading: Icon(Icons.image_outlined, color: context.desk.accent),
        title: Text(widget.file.name, overflow: TextOverflow.ellipsis),
        subtitle: Text(formatBytes(widget.file.size)),
      ),
    );
    return FutureBuilder(
      future: _bytes,
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) return name;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: Image.memory(
              bytes,
              fit: BoxFit.contain,
              semanticLabel: widget.file.name,
              errorBuilder: (_, _, _) => name,
            ),
          ),
        );
      },
    );
  }
}
