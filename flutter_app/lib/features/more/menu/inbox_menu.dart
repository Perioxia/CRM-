import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> inboxMenu(AppRole role) => const [
  AppMenuItem('/chat', 'Chat', Icons.forum_outlined),
  AppMenuItem('/search', 'Search', Icons.search),
  AppMenuItem('/appointments', 'Appointments', Icons.event_outlined),
  AppMenuItem('/conversations', 'Conversations', Icons.chat_outlined),
  AppMenuItem('/assistant', 'AI Assistant', Icons.auto_awesome_outlined),
  AppMenuItem('/notifications', 'Notifications', Icons.notifications_outlined),
  AppMenuItem('/report-bug', 'Report Bug', Icons.bug_report_outlined),
];
