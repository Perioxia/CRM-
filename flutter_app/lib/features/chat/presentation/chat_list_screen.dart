import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/features/chat/chat_format.dart';
import 'package:perioxia_crm/features/chat/chat_inbox.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

class ChatListScreen extends ConsumerWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(chatServiceProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Chat'))),
      floatingActionButton: ListenableBuilder(
        listenable: service,
        builder: (context, _) => service.availability == ChatAvailability.ready
            ? FloatingActionButton.extended(
                onPressed: () => context.push('/chat/new'),
                icon: const Icon(Icons.edit_outlined),
                label: Text(context.t('New chat')),
              )
            : const SizedBox.shrink(),
      ),
      body: ChatGate(service: service, builder: (_) => const _Conversations()),
    );
  }
}

/// A section heading or a conversation.
typedef _Row = ({String? heading, ChatConversation? chat});

class _Conversations extends ConsumerStatefulWidget {
  const _Conversations();

  @override
  ConsumerState<_Conversations> createState() => _ConversationsState();
}

class _ConversationsState extends ConsumerState<_Conversations> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(chatServiceProvider);
    final inbox = ref.watch(chatInboxProvider);
    return ListenableBuilder(
      listenable: Listenable.merge([service, inbox]),
      builder: (context, _) => Column(
        children: [
          ChatConnectionNotice(service: service),
          if (inbox.loaded && inbox.error != null)
            ChatNotice(
              text: context.t(errorMessage(inbox.error!)),
              onRetry: inbox.load,
            ),
          if (inbox.items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: TextField(
                onChanged: (value) =>
                    setState(() => _filter = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: context.t('Search conversations'),
                ),
              ),
            ),
          Expanded(child: _list(context, service, inbox)),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, ChatService service, ChatInbox inbox) {
    if (!inbox.loaded) {
      if (inbox.error == null) return const AppLoadingIndicator();
      return ScrollableFill(
        child: ErrorBanner(
          message: context.t(errorMessage(inbox.error!)),
          onRetry: inbox.load,
        ),
      );
    }
    if (inbox.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: inbox.load,
        child: ScrollableFill(
          child: EmptyState(
            icon: Icons.forum_outlined,
            title: context.t('No conversations yet'),
            subtitle: context.t(
              'Start a conversation with anyone in your company.',
            ),
          ),
        ),
      );
    }
    final visible = _filter.isEmpty
        ? inbox.items
        : inbox.items
              .where((c) => c.title.toLowerCase().contains(_filter))
              .toList();
    final sectioned = visible.any((c) => c.isTeam);
    final rows = <_Row>[
      for (final team in [true, false])
        if (visible.any((c) => c.isTeam == team)) ...[
          if (sectioned)
            (heading: team ? 'Teams' : 'Direct messages', chat: null),
          for (final chat in visible.where((c) => c.isTeam == team))
            (heading: null, chat: chat),
        ],
    ];
    final footer = inbox.hasMore ? 1 : 0;
    return RefreshIndicator(
      onRefresh: inbox.load,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: rows.length + footer + (rows.isEmpty ? 1 : 0),
        itemBuilder: (context, index) {
          if (rows.isEmpty && index == 0) {
            return Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                context.t('No conversations found'),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.desk.textMuted),
              ),
            );
          }
          if (index >= rows.length) return _more(context, inbox);
          final row = rows[index];
          if (row.heading != null) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                context.t(row.heading!),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.desk.textMuted,
                ),
              ),
            );
          }
          return _ConversationTile(
            chat: row.chat!,
            service: service,
            online: inbox.online,
          );
        },
      ),
    );
  }

  Widget _more(BuildContext context, ChatInbox inbox) {
    if (inbox.moreError != null) {
      return ErrorBanner(
        message: context.t(errorMessage(inbox.moreError!)),
        onRetry: inbox.retryMore,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) inbox.loadMore();
    });
    return const Padding(
      padding: EdgeInsets.all(16),
      child: AppLoadingIndicator(),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.chat,
    required this.service,
    required this.online,
  });

  final ChatConversation chat;
  final ChatService service;
  final Set<int> online;

  String _preview(BuildContext context, bool typing) {
    if (typing) return context.t('typing…');
    final last = chat.lastMessage;
    if (last == null) return context.t('No messages yet');
    final call = last.call;
    if (call != null) return context.t(chatCallLabel(call, service.myId).text);
    final who = last.senderId == service.myId
        ? context.t('You')
        : chat.isTeam
        ? chat.memberName(last.senderId) ?? ''
        : '';
    var text = last.preview ?? '';
    if (text.isEmpty) {
      text = last.attachment != null
          ? context.t(chatAttachmentLabel(last.attachment!))
          : context.t('Message unavailable');
    }
    return who.isEmpty ? text : '$who: $text';
  }

  @override
  Widget build(BuildContext context) {
    final other = chat.otherUser;
    final typingId = service.typingIn(chat.id);
    final typing = typingId != null && typingId != service.myId;
    final meta = chat.isTeam
        ? context.t('{count} members', {'count': chat.memberCount})
        : other == null || !other.isActive
        ? context.t('Deactivated')
        : context.t(chatRoleLabel(other.role));
    final unread = chat.unread;
    return ListTile(
      leading: ChatAvatar(
        name: chat.title,
        group: chat.isTeam,
        online: !chat.isTeam && online.contains(other?.id),
        inactive: !chat.canSend,
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              chat.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: unread > 0 ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
          if (chat.lastMessageAt != null) ...[
            const SizedBox(width: 8),
            Text(
              context.t(chatListTimeLabel(chat.lastMessageAt!)),
              style: TextStyle(fontSize: 11, color: context.desk.textMuted),
            ),
          ],
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _preview(context, typing),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    color: typing
                        ? context.desk.accent
                        : unread > 0
                        ? context.desk.textPrimary
                        : context.desk.textSecondary,
                  ),
                ),
              ),
              if (unread > 0) ...[
                const SizedBox(width: 8),
                Badge(
                  label: Text(unread > 99 ? '99+' : '$unread'),
                  backgroundColor: context.desk.accent,
                  textColor: context.desk.accentForeground,
                ),
              ],
            ],
          ),
          Text(
            meta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 11, color: context.desk.textMuted),
          ),
        ],
      ),
      onTap: () => context.push('/chat/${chat.id}'),
    );
  }
}
