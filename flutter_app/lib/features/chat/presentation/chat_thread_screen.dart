import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/features/calls/call_controller.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';
import 'package:perioxia_crm/features/chat/chat_thread.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_composer.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_message_tile.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

/// How close to the newest message still counts as reading it.
const _nearBottom = 120.0;

class ChatThreadScreen extends ConsumerWidget {
  const ChatThreadScreen({super.key, required this.conversationId});

  final int conversationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(chatServiceProvider);
    return ListenableBuilder(
      listenable: service,
      builder: (context, _) => service.availability == ChatAvailability.ready
          ? _Thread(conversationId: conversationId)
          : Scaffold(
              appBar: AppBar(title: Text(context.t('Chat'))),
              body: ChatGate(
                service: service,
                builder: (_) => const SizedBox(),
              ),
            ),
    );
  }
}

class _Thread extends ConsumerStatefulWidget {
  const _Thread({required this.conversationId});

  final int conversationId;

  @override
  ConsumerState<_Thread> createState() => _ThreadState();
}

class _ThreadState extends ConsumerState<_Thread> {
  final _scroll = ScrollController();
  final _centerKey = const ValueKey('chat-older');
  bool _atBottom = true;
  bool _unseenBelow = false;
  String _newest = '';

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _afterFrame(VoidCallback action) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) action();
    });
  }

  /// The list is lazy, so the far end can move once more after a jump.
  void _jumpToNewest([int tries = 4]) {
    _afterFrame(() {
      if (!_scroll.hasClients) return;
      final position = _scroll.position;
      if (position.pixels - position.minScrollExtent < 0.5) return;
      position.jumpTo(position.minScrollExtent);
      if (tries > 1) _jumpToNewest(tries - 1);
    });
  }

  bool _onScroll(ScrollNotification note, ChatThread thread) {
    if (note.depth != 0 || note is! ScrollUpdateNotification) return false;
    final metrics = note.metrics;
    final near = metrics.pixels - metrics.minScrollExtent < _nearBottom;
    if (near != _atBottom) {
      _atBottom = near;
      if (near) {
        setState(() => _unseenBelow = false);
        thread.markRead();
      }
    }
    if (metrics.maxScrollExtent - metrics.pixels < 200 &&
        thread.olderError == null) {
      _afterFrame(thread.loadOlder);
    }
    return false;
  }

  /// Follows new messages and reports what has been seen.
  void _onContent(ChatThread thread, List<ChatEntry> entries) {
    final newest = entries.isEmpty ? '' : entries.last.key;
    final changed = newest != _newest;
    final mine = entries.isNotEmpty && entries.last.outgoing != null;
    _newest = newest;
    if (changed && (mine || _atBottom)) {
      _atBottom = true;
      _unseenBelow = false;
      _jumpToNewest();
    } else if (changed) {
      _unseenBelow = true;
    }
    final visible = ModalRoute.of(context)?.isCurrent ?? true;
    if (_atBottom && visible) _afterFrame(thread.markRead);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(chatServiceProvider);
    final thread = ref.watch(chatThreadProvider(widget.conversationId));
    return ListenableBuilder(
      listenable: Listenable.merge([service, thread]),
      builder: (context, _) {
        final chat = thread.conversation;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 0,
            title: chat == null
                ? Text(context.t('Chat'))
                : _Header(chat: chat, service: service, thread: thread),
            actions: [
              if (chat != null && !chat.isTeam && service.info!.callsEnabled)
                _CallAction(chat: chat),
            ],
          ),
          body: _body(context, service, thread),
        );
      },
    );
  }

  Widget _body(BuildContext context, ChatService service, ChatThread thread) {
    if (thread.gone) return _problem(context, 'This chat is not available');
    if (!thread.ready) {
      final error = thread.error;
      if (error == null) return const AppLoadingIndicator();
      return _problem(context, errorMessage(error), onRetry: thread.load);
    }
    final chat = thread.conversation!;
    final entries = chatEntries(
      chat,
      thread.messages,
      service.outbox(chat.id),
      service.myId,
      otherLastRead: thread.otherLastRead,
    );
    _onContent(thread, entries);
    return Column(
      children: [
        ChatConnectionNotice(service: service),
        if (thread.refreshError != null)
          ChatNotice(
            text: context.t(errorMessage(thread.refreshError!)),
            onRetry: thread.fetchNew,
          ),
        Expanded(
          child: Stack(
            children: [
              _messages(context, service, thread, entries),
              if (_unseenBelow)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      setState(() {
                        _atBottom = true;
                        _unseenBelow = false;
                      });
                      _jumpToNewest();
                    },
                    icon: const Icon(Icons.arrow_downward, size: 16),
                    label: Text(context.t('New messages')),
                  ),
                ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: chat.canSend
              ? ChatComposer(
                  maxChars: service.info!.maxBodyChars,
                  files: service.info!.files,
                  onSend: (text) => service.send(chat.id, text),
                  onSendFile: (file, caption) =>
                      service.sendFile(chat.id, file, caption),
                  onTyping: () => service.sendTyping(chat.id),
                )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    context.t(
                      'This person has been deactivated. You can read past messages but not send new ones.',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.desk.textMuted),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _problem(
    BuildContext context,
    String message, {
    VoidCallback? onRetry,
  }) => ScrollableFill(
    child: ErrorBanner(message: context.t(message), onRetry: onRetry),
  );

  Widget _messages(
    BuildContext context,
    ChatService service,
    ChatThread thread,
    List<ChatEntry> entries,
  ) {
    final chat = thread.conversation!;
    if (entries.isEmpty) {
      return ScrollableFill(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.t(
              chat.isTeam
                  ? 'This chat is only for people on this team.'
                  : 'Say hello to start the conversation.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(color: context.desk.textMuted),
          ),
        ),
      );
    }
    // Splitting at a fixed message keeps the view still when new ones arrive
    // while older ones are being read.
    final anchor = thread.anchorSeq ?? 0;
    final split = entries.indexWhere(
      (e) => e.message == null || e.message!.seq > anchor,
    );
    final older = split < 0 ? entries : entries.sublist(0, split);
    final newer = split < 0 ? const <ChatEntry>[] : entries.sublist(split);
    final typingId = service.typingIn(chat.id);
    final typing = typingId != null && typingId != service.myId;

    Widget tile(ChatEntry entry) => ChatMessageTile(
      key: ValueKey(entry.key),
      entry: entry,
      service: service,
      thread: thread,
    );

    return NotificationListener<ScrollNotification>(
      onNotification: (note) => _onScroll(note, thread),
      child: CustomScrollView(
        controller: _scroll,
        reverse: true,
        center: _centerKey,
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverList.builder(
              itemCount: newer.length + (typing ? 1 : 0),
              itemBuilder: (context, index) => index < newer.length
                  ? tile(newer[index])
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        context.t('typing…'),
                        style: TextStyle(color: context.desk.accent),
                      ),
                    ),
            ),
          ),
          SliverPadding(
            key: _centerKey,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverList.builder(
              itemCount: older.length + 1,
              itemBuilder: (context, index) => index < older.length
                  ? tile(older[older.length - 1 - index])
                  : _olderHeader(context, thread),
            ),
          ),
        ],
      ),
    );
  }

  Widget _olderHeader(BuildContext context, ChatThread thread) {
    if (thread.olderError != null) {
      return ErrorBanner(
        message: context.t(errorMessage(thread.olderError!)),
        onRetry: thread.loadOlder,
      );
    }
    if (thread.loadingOlder) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: AppLoadingIndicator(size: 20),
      );
    }
    if (!thread.hasMoreBefore) return const SizedBox(height: 8);
    return Center(
      child: TextButton(
        onPressed: thread.loadOlder,
        child: Text(context.t('Load older messages')),
      ),
    );
  }
}

class _CallAction extends ConsumerWidget {
  const _CallAction({required this.chat});

  final ChatConversation chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calls = ref.watch(callControllerProvider);
    return ListenableBuilder(
      listenable: calls,
      builder: (context, _) {
        final other = chat.otherUser;
        final active = other?.isActive ?? false;
        return IconButton(
          tooltip: !active
              ? context.t('This person has been deactivated')
              : !ref.watch(chatServiceProvider).live
              ? context.t('Calls need a live connection')
              : '${context.t('Voice call')} ${other!.fullName}',
          onPressed: calls.canCall && active
              ? () => calls.startCall(chat.id, other!.fullName)
              : null,
          icon: const Icon(Icons.call_outlined),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.chat,
    required this.service,
    required this.thread,
  });

  final ChatConversation chat;
  final ChatService service;
  final ChatThread thread;

  String _subtitle(BuildContext context) {
    final typingId = service.typingIn(chat.id);
    final typing = typingId != null && typingId != service.myId;
    if (chat.isTeam) {
      if (typing) {
        final name = chat.memberName(typingId);
        final label = context.t('typing…');
        return name == null ? label : '$name · $label';
      }
      final here = chat.members
          .where(
            (m) =>
                m.id != service.myId &&
                m.isActive &&
                thread.online.contains(m.id),
          )
          .length;
      return [
        context.t('{count} members', {'count': chat.memberCount}),
        if (here > 0) context.t('{count} online', {'count': here}),
      ].join(' · ');
    }
    final other = chat.otherUser;
    if (other == null || !other.isActive) return context.t('Deactivated');
    if (typing) return context.t('typing…');
    return chatPersonSubtitle(
      context,
      other,
      online: thread.online.contains(other.id),
    );
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ChatAvatar(
        name: chat.title,
        group: chat.isTeam,
        online: !chat.isTeam && thread.online.contains(chat.otherUser?.id),
        inactive: !chat.canSend,
        radius: 17,
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              chat.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.2),
              style: const TextStyle(fontSize: 16),
            ),
            Text(
              _subtitle(context),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.2),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: context.desk.textSecondary,
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
