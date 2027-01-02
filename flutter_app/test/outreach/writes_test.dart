import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/outreach/presentation/campaigns_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/connection_screens.dart';
import 'package:perioxia_crm/features/outreach/presentation/email_templates_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/lead_sheet_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/mass_email_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/telephony_settings_screen.dart';
import 'package:perioxia_crm/features/outreach/presentation/whatsapp_settings_screen.dart';

import '../admin/harness.dart';
import 'support.dart';

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, text);
  await tester.pumpAndSettle();
}

Finder _button(String text) => find.ancestor(
  of: find.text(text),
  matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
);

/// Lets a snack bar leave, so it covers no button.
Future<void> _clearSnack(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 5));
  await tester.pumpAndSettle();
}

/// Confirms the open dialog with its own button.
Future<void> _confirm(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AlertDialog), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('creates a campaign from a template', (tester) async {
    final server = outreachServer()..replies['/api/campaigns'] = {'id': 1};
    await pumpScreen(tester, const CampaignsScreen(), server);
    await tapVisible(tester, find.text('New campaign'));
    await _type(tester, 'Name', 'Launch');
    await tapVisible(tester, find.text('Choose a template'));
    await tester.tap(find.text('Outreach QA welcome').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, _button('Create draft'));
    expect(writes(server), [
      'POST /api/campaigns {"name":"Launch","subject":"Welcome",'
          '"body":"Hello from outreach QA","audience":"leads"}',
    ]);
  });

  testWidgets('sends a draft only after confirming, and reports the totals', (
    tester,
  ) async {
    final draft = {...sample('campaign') as Map, 'status': 'draft'};
    final server = outreachServer()
      ..routes['/api/campaigns/1'] = draft
      ..replies['/api/campaigns/1/send'] = {
        'sent': 2,
        'skipped': 1,
        'failed': 3,
        'campaign': draft,
      };
    await pumpScreen(tester, const CampaignDetailScreen(campaignId: 1), server);
    await tapVisible(tester, _button('Send'));
    expect(find.textContaining('Outreach QA draft'), findsWidgets);
    await _confirm(tester, 'Cancel');
    expect(writes(server), isEmpty);
    await tapVisible(tester, _button('Send'));
    await _confirm(tester, 'Send');
    expect(writes(server), ['POST /api/campaigns/1/send']);
    expect(find.text('Sent 2, skipped 1, failed 3'), findsOneWidget);
  });

  testWidgets('sends a campaign with audience ids without crashing', (
    tester,
  ) async {
    final draft = {
      ...sample('campaign') as Map,
      'status': 'draft',
      'audience': 'ids',
    };
    final server = outreachServer()
      ..routes['/api/campaigns/1'] = draft
      ..replies['/api/campaigns/1/send'] = {
        'sent': 1,
        'skipped': 0,
        'failed': 0,
        'campaign': draft,
      };
    await pumpScreen(tester, const CampaignDetailScreen(campaignId: 1), server);
    await tapVisible(tester, _button('Send'));
    expect(find.textContaining('Selected records'), findsWidgets);
    await _confirm(tester, 'Send');
    expect(writes(server), ['POST /api/campaigns/1/send']);
    expect(find.text('Sent 1, skipped 0, failed 0'), findsOneWidget);
  });

  testWidgets('deletes a campaign after confirming', (tester) async {
    final server = outreachServer();
    await pumpScreen(tester, const CampaignDetailScreen(campaignId: 1), server);
    await tapVisible(tester, _button('Delete'));
    await _confirm(tester, 'Delete');
    expect(writes(server), ['DELETE /api/campaigns/1']);
  });

  testWidgets('mass email posts the audience after confirming', (tester) async {
    final server = outreachServer()
      ..replies['/api/mass-email'] = {'sent': 1, 'skipped': 0, 'failed': 0};
    await pumpScreen(tester, const MassEmailScreen(), server);
    await _type(tester, 'Subject', 'Offer');
    await _type(tester, 'Body', 'Text');
    await tapVisible(tester, _button('Send now'));
    await _confirm(tester, 'Send now');
    expect(writes(server), [
      'POST /api/mass-email {"subject":"Offer","body":"Text",'
          '"audience":"leads"}',
    ]);
  });

  testWidgets('adds and deletes an email template', (tester) async {
    final server = outreachServer();
    await pumpScreen(tester, const EmailTemplatesScreen(), server);
    await _type(tester, 'Name', 'Hi');
    await _type(tester, 'Subject', 'S');
    await _type(tester, 'Body', 'B');
    await tapVisible(tester, _button('Save'));
    await _clearSnack(tester);
    await tapVisible(tester, _button('Delete'));
    await _confirm(tester, 'Delete');
    expect(writes(server), [
      'POST /api/email-templates {"name":"Hi","subject":"S","body":"B"}',
      'DELETE /api/email-templates/1',
    ]);
  });

  testWidgets('syncs and disconnects a connected mailbox', (tester) async {
    final server = outreachServer()
      ..routes['/api/mailbox'] = {
        ...sample('mailbox') as Map,
        'connected': true,
        'provider': 'google',
        'email': 'me@example.com',
        'status': 'active',
      }
      ..replies['/api/mailbox/sync'] = {'imported': 4};
    await pumpScreen(tester, const EmailSettingsScreen(), server);
    await tapVisible(tester, _button('Sync now'));
    expect(find.text('Imported 4 matching message(s).'), findsOneWidget);
    await _clearSnack(tester);
    await tapVisible(tester, _button('Disconnect'));
    expect(find.text('me@example.com'), findsOneWidget);
    await _confirm(tester, 'Disconnect');
    expect(writes(server), ['POST /api/mailbox/sync', 'DELETE /api/mailbox']);
  });

  testWidgets('pulls calendar events', (tester) async {
    final server = outreachServer()
      ..routes['/api/calendar'] = {
        ...sample('calendar') as Map,
        'connected': true,
        'status': 'active',
        'email': 'me@example.com',
      }
      ..replies['/api/calendar/sync'] = {'created': 2, 'updated': 1};
    await pumpScreen(tester, const CalendarSettingsScreen(), server);
    await tapVisible(tester, _button('Pull events from calendar'));
    expect(writes(server), ['POST /api/calendar/sync']);
    expect(find.text('Pulled events: 2 created, 1 updated.'), findsOneWidget);
  });

  testWidgets('saves the booking link', (tester) async {
    final server = outreachServer()
      ..routes['/api/meetings/booking'] = {
        'slug': null,
        'host_user_id': null,
        'host_name': null,
        'public_path': null,
        'is_live': false,
      }
      ..replies['/api/meetings/booking'] = {
        'slug': 'visits',
        'host_user_id': 1,
        'host_name': 'QA Admin',
        'public_path': '/book/visits',
        'is_live': true,
      };
    await pumpScreen(tester, const CalendarSettingsScreen(), server);
    await _type(tester, 'Slug', 'visits');
    await tapVisible(tester, find.text('Select a host'));
    await tester.tap(find.text('QA Admin').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, _button('Save booking link'));
    expect(writes(server), [
      'PATCH /api/meetings/booking {"slug":"visits","host_user_id":1}',
    ]);
    expect(find.text('Booking page is live.'), findsOneWidget);
  });

  testWidgets('saves and syncs the lead sheet', (tester) async {
    final server = outreachServer()
      ..routes['/api/import/sheets'] = {
        ...sample('lead_sheet') as Map,
        'url': 'https://docs.google.com/spreadsheets/d/abc',
      }
      ..replies['/api/import/sheets'] = {
        'url': 'https://docs.google.com/spreadsheets/d/xyz',
        'last_result': null,
        'last_synced_at': null,
      };
    await pumpScreen(tester, const LeadSheetScreen(), server);
    await _type(
      tester,
      'Google Sheets link',
      'https://docs.google.com/spreadsheets/d/xyz',
    );
    await tapVisible(tester, _button('Save'));
    await _clearSnack(tester);
    await tapVisible(tester, _button('Sync now'));
    expect(writes(server), [
      'PUT /api/import/sheets '
          '{"url":"https://docs.google.com/spreadsheets/d/xyz"}',
      'POST /api/import/sheets/sync',
    ]);
  });

  testWidgets('saves the WhatsApp connection and manages templates', (
    tester,
  ) async {
    final server = outreachServer()
      ..replies['/api/whatsapp/connection'] = {
        'configured': true,
        'source': '917834811114',
        'cadence_template_id': null,
        'webhook_path': '/api/whatsapp/webhook?key=1.abc',
      };
    await pumpScreen(tester, const WhatsAppSettingsScreen(), server);
    await _type(tester, 'Source WhatsApp number', '917834811114');
    await _type(tester, 'API key', 'secret-key');
    await tapVisible(tester, _button('Save connection'));
    await _confirm(tester, 'Save connection');
    await _clearSnack(tester);
    await _type(tester, 'Internal name', 'Hello');
    await _type(tester, 'Gupshup template id', 'gs-1');
    await _type(
      tester,
      'Variable keys, comma-separated (name, company)',
      'name, company',
    );
    await tapVisible(tester, _button('Save template'));
    await _clearSnack(tester);
    await tapVisible(tester, find.byTooltip('Delete inbox_qa_followup'));
    await _confirm(tester, 'Delete');
    expect(writes(server), [
      'PUT /api/whatsapp/connection {"source":"917834811114",'
          '"cadence_template_id":null,"api_key":"secret-key"}',
      'POST /api/whatsapp/templates {"name":"Hello",'
          '"provider_template_id":"gs-1","language":"en",'
          '"variable_keys":["name","company"]}',
      'DELETE /api/whatsapp/templates/1',
    ]);
  });

  testWidgets('saves my softphone settings', (tester) async {
    final server = outreachServer()
      ..replies['/api/telephony/me'] = sample('telephony_me');
    await pumpScreen(
      tester,
      const TelephonySettingsScreen(),
      server,
      role: AppRole.sales,
    );
    await tapVisible(
      tester,
      find.text('Also ring my mobile for inbound calls'),
    );
    await tapVisible(tester, _button('Save my settings'));
    expect(writes(server), [
      'PUT /api/telephony/me '
          '{"twilio_phone_number":"","twilio_ring_mobile":false}',
    ]);
  });

  testWidgets('saving an unconfigured provider does not send blank fields', (
    tester,
  ) async {
    final blank = {
      'configured': false,
      'caller_id': null,
      'sid': null,
      'subdomain': 'api.exotel.com',
      'has_agent_phone': false,
      'provider': null,
      'twilio': {
        'configured': false,
        'account_sid': null,
        'api_key_sid': null,
        'twiml_app_sid': null,
        'phone_number': null,
        'default_user_id': null,
        'ring_mobile_default': true,
      },
    };
    final server = outreachServer()
      ..routes['/api/telephony/connection'] = blank
      ..replies['/api/telephony/connection'] = blank;
    await pumpScreen(tester, const TelephonySettingsScreen(), server);
    await _type(tester, 'Auth token', 'the-token');
    await tapVisible(tester, _button('Save Twilio'));
    await _confirm(tester, 'Save Twilio');
    await _clearSnack(tester);
    await tapVisible(tester, _button('Save Exotel'));
    await _confirm(tester, 'Save Exotel');
    expect(writes(server).where((call) => call.startsWith('PUT')), [
      'PUT /api/telephony/connection {"twilio_ring_mobile_default":true,'
          '"twilio_default_user_id":0,"twilio_auth_token":"the-token"}',
      'PUT /api/telephony/connection {"subdomain":"api.exotel.com"}',
    ]);
  });

  testWidgets('saving Twilio or Exotel refreshes the configuration banner', (
    tester,
  ) async {
    final unconfigured = <String, Object?>{
      'configured': false,
      'caller_id': null,
      'sid': null,
      'subdomain': 'api.exotel.com',
      'has_agent_phone': false,
      'provider': null,
      'twilio': {
        'configured': false,
        'account_sid': null,
        'api_key_sid': null,
        'twiml_app_sid': null,
        'phone_number': null,
        'default_user_id': null,
        'ring_mobile_default': true,
      },
    };
    final configured = <String, Object?>{
      ...unconfigured,
      'configured': true,
      'twilio': {
        ...(unconfigured['twilio'] as Map<String, Object?>),
        'configured': true,
        'account_sid': 'AC123',
      },
    };
    final server = _UpdatingTelephonyServer(
      samples,
      initial: unconfigured,
      afterSave: configured,
      initialMe: {
        ...(sample('telephony_me') as Map<String, Object?>),
        'twilio_configured': false,
      },
      afterSaveMe: {
        ...(sample('telephony_me') as Map<String, Object?>),
        'twilio_configured': true,
      },
    );
    await pumpScreen(tester, const TelephonySettingsScreen(), server);
    expect(
      find.text(
        'Company Twilio is not configured yet. Ask an admin or MD to finish Settings → Telephony.',
      ),
      findsOneWidget,
    );
    expect(find.text('Not configured yet.'), findsNWidgets(2));

    await _type(tester, 'Auth token', 'the-token');
    await tapVisible(tester, _button('Save Twilio'));
    await _confirm(tester, 'Save Twilio');
    await _clearSnack(tester);
    expect(
      find.text(
        'Company Twilio is configured. Call from a lead or client page.',
      ),
      findsOneWidget,
    );
    expect(find.text('Twilio is configured.'), findsOneWidget);
    expect(find.text('Exotel is configured.'), findsOneWidget);
  });

  testWidgets('a refused connect shows the reason', (tester) async {
    final server = outreachServer()
      ..routes['/api/mailbox'] = {
        ...sample('mailbox') as Map,
        'providers': {'google': true, 'microsoft': false},
      }
      ..failures['/api/mailbox/oauth/google/start'] = (
        503,
        'OAuth provider not configured',
      );
    await pumpScreen(tester, const EmailSettingsScreen(), server);
    await tapVisible(tester, _button('Connect Gmail'));
    expect(find.text('OAuth provider not configured'), findsOneWidget);
  });
}

class _UpdatingTelephonyServer extends AdminServer {
  _UpdatingTelephonyServer(
    super.routes, {
    required Map<String, Object?> initial,
    required this.afterSave,
    required Map<String, Object?> initialMe,
    required this.afterSaveMe,
  }) {
    routes['/api/telephony/connection'] = initial;
    routes['/api/telephony/me'] = initialMe;
    replies['/api/telephony/connection'] = afterSave;
  }

  final Map<String, Object?> afterSave;
  final Map<String, Object?> afterSaveMe;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    if (options.method == 'PUT' &&
        options.uri.path == '/api/telephony/connection') {
      routes['/api/telephony/connection'] = afterSave;
      routes['/api/telephony/me'] = afterSaveMe;
    }
    return super.fetch(options, requestStream, cancelFuture);
  }
}
