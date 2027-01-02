import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_names.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/ai_assistant/presentation/ai_assistant_screen.dart';
import 'package:perioxia_crm/features/appointments/presentation/appointments_screen.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_list_screen.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_thread_screen.dart';
import 'package:perioxia_crm/features/chat/presentation/new_chat_screen.dart';
import 'package:perioxia_crm/features/conversations/presentation/conversation_thread_screen.dart';
import 'package:perioxia_crm/features/conversations/presentation/conversations_screen.dart';
import 'package:perioxia_crm/features/notifications/presentation/notifications_screen.dart';
import 'package:perioxia_crm/features/search/presentation/search_screen.dart';
import 'package:perioxia_crm/features/support/presentation/bug_report_screen.dart';

List<RouteBase> get inboxRoutes => [
  GoRoute(path: '/search', builder: (_, _) => const SearchScreen()),
  GoRoute(
    path: '/chat',
    redirect: (_, state) {
      if (state.uri.path != '/chat') return null;
      final id = int.tryParse(state.uri.queryParameters['c'] ?? '');
      return id == null ? null : '/chat/$id';
    },
    builder: (_, _) => const ChatListScreen(),
    routes: [
      GoRoute(path: 'new', builder: (_, _) => const NewChatScreen()),
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => ChatThreadScreen(conversationId: id)),
      ),
    ],
  ),
  GoRoute(
    path: '/appointments',
    name: RouteNames.appointments,
    builder: (_, _) => const AppointmentsScreen(),
  ),
  GoRoute(
    path: '/conversations',
    name: RouteNames.conversations,
    builder: (_, _) => const ConversationsScreen(),
    routes: [
      GoRoute(
        path: 'thread',
        name: RouteNames.conversationThread,
        builder: (_, state) {
          final query = state.uri.queryParameters;
          final name = query['name'] ?? '';
          return ConversationThreadScreen(
            leadId: int.tryParse(query['leadId'] ?? ''),
            clientId: int.tryParse(query['clientId'] ?? ''),
            title: name.isEmpty ? 'Conversation' : name,
            phone: query['phone'],
          );
        },
      ),
    ],
  ),
  GoRoute(
    path: '/notifications',
    name: RouteNames.notifications,
    builder: (_, _) => const NotificationsScreen(),
  ),
  GoRoute(
    path: '/assistant',
    name: RouteNames.aiAssistant,
    builder: (_, _) => const AiAssistantScreen(),
  ),
  GoRoute(
    path: '/report-bug',
    name: RouteNames.bugReport,
    builder: (_, _) => const BugReportScreen(),
  ),
];
