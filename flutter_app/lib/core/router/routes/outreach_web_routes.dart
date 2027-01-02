import 'package:go_router/go_router.dart';
import 'package:perioxia_crm/core/router/route_params.dart';
import 'package:perioxia_crm/features/outreach/presentation/campaigns_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/connection_screens.dart';
import 'package:perioxia_crm/features/outreach/presentation/email_templates_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/lead_sheet_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/mass_email_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/telephony_settings_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/whatsapp_settings_screen.dart';

GoRoute _screen(String path, GoRouterWidgetBuilder builder) =>
    GoRoute(path: path, builder: builder);

List<RouteBase> get outreachWebRoutes => [
  _screen('/mass-email', (_, _) => const MassEmailScreen()),
  _screen(
    '/settings/email',
    (_, state) => EmailSettingsScreen(
      oauthStatus: state.uri.queryParameters['mailbox'],
      oauthError: state.uri.queryParameters['mailbox_error'],
    ),
  ),
  _screen('/settings/email-templates', (_, _) => const EmailTemplatesScreen()),
  _screen(
    '/settings/calendar',
    (_, state) => CalendarSettingsScreen(
      oauthStatus: state.uri.queryParameters['calendar'],
      oauthError: state.uri.queryParameters['calendar_error'],
    ),
  ),
  _screen('/settings/telephony', (_, _) => const TelephonySettingsScreen()),
  _screen('/settings/whatsapp', (_, _) => const WhatsAppSettingsScreen()),
  _screen('/settings/lead-sheet', (_, _) => const LeadSheetScreen()),
  GoRoute(
    path: '/campaigns',
    builder: (_, _) => const CampaignsScreen(),
    routes: [
      GoRoute(
        path: ':id',
        builder: (_, state) =>
            withId(state, (id) => CampaignDetailScreen(campaignId: id)),
      ),
    ],
  ),
];
