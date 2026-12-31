import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/chat/chat_inbox.dart';
import 'package:perioxia_crm/features/chat/chat_service.dart';
import 'package:perioxia_crm/features/chat/chat_socket.dart';
import 'package:perioxia_crm/features/chat/chat_thread.dart';

/// The signed-in company user, or null.
int? _chatUser(AuthState auth) =>
    auth.status == AuthStatus.authenticated && auth.user?.companyId != null
    ? auth.user!.id
    : null;

/// Lives for one user and team. It outlives the chat screens, so that messages
/// waiting to be sent survive leaving a thread.
final chatServiceProvider = Provider<ChatService>((ref) {
  // Read, not watched: this provider decides below when a team switch replaces
  // the service.
  final service = ChatService(
    repository: ref.read(chatRepositoryProvider),
    connect: ref.watch(chatSocketConnectorProvider),
    signedIn: _chatUser(ref.read(authProvider)) != null,
  );
  void end() {
    service.dispose();
    if (ref.mounted) ref.invalidateSelf();
  }

  // Listened to rather than watched: the socket has to close the moment the
  // user or team changes, not when something next reads this provider.
  ref.listen(authProvider.select(_chatUser), (_, _) => end());
  // A team switch waits for a call to finish.
  ref.listen(
    dataScopeProvider,
    (_, _) => service.inCall ? service.afterCall = end : end(),
  );
  ref.onDispose(service.dispose);
  return service;
});

/// Unread chat messages, for a badge. Watching it connects chat.
final chatUnreadProvider = NotifierProvider<ChatUnread, int>(ChatUnread.new);

class ChatUnread extends Notifier<int> {
  @override
  int build() {
    final service = ref.watch(chatServiceProvider);
    void update() => state = service.unreadTotal;
    service.addListener(update);
    ref.onDispose(() => service.removeListener(update));
    return service.unreadTotal;
  }
}

final chatInboxProvider = Provider.autoDispose<ChatInbox>((ref) {
  final inbox = ChatInbox(
    ref.watch(chatServiceProvider),
    ref.watch(chatRepositoryProvider),
  );
  ref.onDispose(inbox.dispose);
  return inbox;
});

final chatThreadProvider = Provider.autoDispose.family<ChatThread, int>((
  ref,
  conversationId,
) {
  final thread = ChatThread(
    ref.watch(chatServiceProvider),
    ref.watch(chatRepositoryProvider),
    conversationId,
  );
  ref.onDispose(thread.dispose);
  return thread;
});
