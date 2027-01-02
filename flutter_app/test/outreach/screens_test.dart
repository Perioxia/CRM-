import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';
import 'package:perioxia_crm/features/outreach/presentation/campaigns_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/connection_screens.dart';
import 'package:perioxia_crm/features/outreach/presentation/email_templates_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/lead_sheet_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/mass_email_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/telephony_settings_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/whatsapp_settings_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_screen.dart';

import '../admin/harness.dart';
import 'support.dart';

/// Screen, the path of its main load, and a text its data shows.
const _screens = <String, (Widget, String, String)>{
  'campaigns': (CampaignsScreen(), '/api/campaigns', 'Outreach QA draft'),
  'campaign': (
    CampaignDetailScreen(campaignId: 1),
    '/api/campaigns/1',
    'c0@example.com',
  ),
  'mass email': (MassEmailScreen(), '/api/mass-email', 'Outreach QA blast'),
  'email templates': (
    EmailTemplatesScreen(),
    '/api/email-templates',
    'Outreach QA welcome',
  ),
  'mailbox': (EmailSettingsScreen(), '/api/mailbox', 'Connect Gmail'),
  'calendar': (
    CalendarSettingsScreen(),
    '/api/calendar',
    'Connect Google Calendar',
  ),
  'whatsapp': (
    WhatsAppSettingsScreen(),
    '/api/whatsapp/templates',
    'inbox_qa_followup',
  ),
  'lead sheet': (LeadSheetScreen(), '/api/import/sheets', 'Last sync'),
  'telephony': (
    TelephonySettingsScreen(),
    '/api/telephony/me',
    'Exotel click-to-call',
  ),
};

void main() {
  for (final MapEntry(key: name, value: (screen, path, shows))
      in _screens.entries) {
    group(name, () {
      testWidgets('loading then data', (tester) async {
        final server = outreachServer()..gate = Completer<void>();
        await pumpScreen(tester, screen, server, settle: false);
        expect(
          find.byWidgetPredicate((w) => w is ProgressIndicator),
          findsWidgets,
        );
        server.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.textContaining(shows), findsWidgets);
      });

      testWidgets('shows the server error with a retry', (tester) async {
        final server = outreachServer()
          ..failures[path] = (403, 'Not allowed for you');
        await pumpScreen(tester, screen, server);
        expect(find.text('Not allowed for you'), findsOneWidget);
        server.failures.clear();
        await tapVisible(tester, find.text('Retry'));
        expect(find.textContaining(shows), findsWidgets);
      });

      testWidgets('fits in Hindi on a dark theme', (tester) async {
        await pumpScreen(
          tester,
          screen,
          outreachServer(),
          locale: const Locale('hi'),
          theme: AppTheme.dark,
        );
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a key the screen needs is missing: error, not an empty list', (
    tester,
  ) async {
    final server = AdminServer({
      '/api/campaigns': <String, Object?>{'total': 0},
    });
    await pumpScreen(tester, const CampaignsScreen(), server);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No campaigns yet.'), findsNothing);
  });

  testWidgets('empty lists say so', (tester) async {
    final server = AdminServer({
      '/api/campaigns': <String, Object?>{'total': 0, 'items': <Object>[]},
    });
    await pumpScreen(tester, const CampaignsScreen(), server);
    expect(find.text('No campaigns yet.'), findsOneWidget);
  });

  testWidgets('sales reads campaigns and templates but cannot change them', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const CampaignsScreen(),
      outreachServer(),
      role: AppRole.sales,
    );
    expect(find.text('New campaign'), findsNothing);
  });

  testWidgets('a sales user sees only their own softphone settings', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const TelephonySettingsScreen(),
      outreachServer(),
      role: AppRole.sales,
    );
    expect(find.text('My softphone'), findsOneWidget);
    expect(find.text('Twilio softphone'), findsNothing);
    expect(find.text('Save Exotel'), findsNothing);
  });

  testWidgets('mailbox screen shows OAuth success and error banners', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const EmailSettingsScreen(oauthStatus: 'success'),
      outreachServer(),
    );
    expect(find.text('Mailbox connected.'), findsOneWidget);

    await pumpScreen(
      tester,
      const EmailSettingsScreen(oauthError: 'denied'),
      outreachServer(),
    );
    expect(
      find.text('Mailbox connection was cancelled or denied.'),
      findsOneWidget,
    );
  });

  testWidgets('calendar screen shows OAuth success and error banners', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const CalendarSettingsScreen(oauthStatus: 'success'),
      outreachServer(),
    );
    expect(
      find.text(
        'Calendar connected. New meetings will appear on this calendar.',
      ),
      findsOneWidget,
    );

    await pumpScreen(
      tester,
      const CalendarSettingsScreen(oauthError: 'provider'),
      outreachServer(),
    );
    expect(find.text('That calendar provider is not available.'), findsOneWidget);
  });

  testWidgets('sales cannot edit the booking page', (tester) async {
    await pumpScreen(
      tester,
      const CalendarSettingsScreen(),
      outreachServer(),
      role: AppRole.sales,
    );
    expect(find.text('Save booking link'), findsNothing);
    expect(
      find.text('Live as /book/outreach-qa with QA Admin.'),
      findsOneWidget,
    );
  });

  test('menus and settings links follow the web roles', () {
    Set<String> menu(AppRole role) => {
      for (final section in menuSections(role))
        for (final item in section.items) item.path,
    };
    const companySending = {'/settings/whatsapp', '/settings/lead-sheet'};
    const sharedSending = {'/mass-email', '/settings/email-templates'};
    expect(
      menu(AppRole.admin),
      containsAll({...companySending, ...sharedSending, '/campaigns'}),
    );
    expect(menu(AppRole.md), containsAll({...companySending, ...sharedSending}));
    expect(
      menu(AppRole.sales),
      containsAll({
        '/campaigns',
        '/mass-email',
        '/settings/email',
        '/settings/email-templates',
        '/settings/calendar',
        '/settings/telephony',
      }),
    );
    expect(menu(AppRole.sales).intersection(companySending), isEmpty);
    expect(
      menu(AppRole.purchase),
      containsAll({
        '/mass-email',
        '/settings/email',
        '/settings/email-templates',
        '/settings/calendar',
        '/settings/telephony',
      }),
    );
    expect(menu(AppRole.purchase).intersection(companySending), isEmpty);
    expect(menu(AppRole.platformAdmin), isNot(contains('/settings/telephony')));
    expect([
      for (final item in settingsLinks(AppRole.admin)) item.path,
    ], containsAll({'/campaigns', '/mass-email', '/settings/telephony'}));
  });
}
