import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

/// Campaigns and the sending, calling and calendar setup. access_outreach.dart
/// decides who sees each.
List<AppMenuItem> outreachWebMenu(AppRole role) => const [
  AppMenuItem('/campaigns', 'Campaigns', Icons.campaign_outlined),
  AppMenuItem('/mass-email', 'Mass email', Icons.outgoing_mail),
  AppMenuItem('/settings/email', 'Email', Icons.mail_outline),
  AppMenuItem(
    '/settings/email-templates',
    'Email templates',
    Icons.article_outlined,
  ),
  AppMenuItem('/settings/whatsapp', 'WhatsApp templates', Icons.chat_outlined),
  AppMenuItem('/settings/telephony', 'Telephony', Icons.phone_in_talk_outlined),
  AppMenuItem('/settings/calendar', 'Calendar', Icons.calendar_month_outlined),
  AppMenuItem('/settings/lead-sheet', 'Lead sheet', Icons.table_chart_outlined),
];
