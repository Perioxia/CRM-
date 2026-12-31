import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/auth/presentation/two_factor_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_approvals_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_hierarchy_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_team_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_user_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/custom_fields_screen.dart';
import 'package:perioxia_crm/features/leaves/presentation/leave_settings_screen.dart';
import 'package:perioxia_crm/features/modules/presentation/module_records_screen.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';
import 'package:perioxia_crm/features/more/presentation/more_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/accounting_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/api_keys_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/einvoice_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/privacy_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/sandbox_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/scoring_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/sso_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/territories_screen.dart';

import '../admin/harness.dart';
import 'support.dart';

Finder _inDialog(Finder finder) =>
    find.descendant(of: find.byType(AlertDialog), matching: finder);

Future<void> _confirm(WidgetTester tester, String button) async {
  await tester.tap(_inDialog(find.text(button)).last);
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String label, String text) async {
  final field = find.widgetWithText(TextField, label);
  if (field.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      field,
      120,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(field.first);
  await tester.enterText(field.first, text);
  await tester.pumpAndSettle();
}

void main() {
  test('settings screens are offered by role', () {
    Set<String> links(AppRole role) => {
      for (final item in settingsLinks(role)) item.path,
    };
    const setup = {
      '/settings/api-keys',
      '/settings/webhooks',
      '/settings/sso',
      '/settings/accounting',
      '/settings/einvoice',
      '/settings/territories',
      '/settings/sandbox',
      '/settings/scoring',
      '/settings/predictions',
      '/settings/marketplace',
      '/settings/modules',
    };
    for (final role in [AppRole.admin, AppRole.md]) {
      expect(links(role), containsAll({...setup, '/settings/privacy'}));
    }
    for (final role in [AppRole.sales, AppRole.manager, AppRole.purchase]) {
      expect(links(role), contains('/settings/privacy'));
      expect(links(role).intersection(setup), isEmpty);
      expect(canAccess('/settings/api-keys', role), isFalse);
      expect(canAccess('/settings/leave', role), isTrue);
    }
    expect(links(AppRole.platformAdmin), isEmpty);
    expect(sectionOf('/settings/sso?x=1'), '/settings/sso');
    expect(sectionOf('/settings/2fa'), '/settings');
    expect(menuSections(AppRole.sales), isNotEmpty);
  });

  testWidgets('a new API key is confirmed, shown once and not kept', (
    tester,
  ) async {
    final server = settingsServer()
      ..replies['/api/api-keys'] = {'token': 'crm_live_secret'};
    await pumpScreen(tester, const ApiKeysScreen(), server);
    await _type(tester, 'Key name', 'ERP');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Create key'));
    expect(server.writes, isEmpty);
    await _confirm(tester, 'Create key');
    expect(writes(server), [
      'POST /api/api-keys {"name":"ERP","access":"read"}',
    ]);
    expect(find.text('crm_live_secret'), findsOneWidget);
    await _confirm(tester, 'Done');
    expect(find.text('crm_live_secret'), findsNothing);
  });

  testWidgets('revoking a key names it', (tester) async {
    final server = settingsServer();
    await pumpScreen(tester, const ApiKeysScreen(), server);
    await tapVisible(tester, find.text('Revoke'));
    expect(_inDialog(find.textContaining('qa fixture')), findsOneWidget);
    await _confirm(tester, 'Revoke');
    final id = sample('api_keys')['items'][0]['id'];
    expect(writes(server), ['DELETE /api/api-keys/$id']);
  });

  testWidgets('SAML keeps the saved certificate when none is pasted', (
    tester,
  ) async {
    final server = settingsServer();
    await pumpScreen(tester, const SsoScreen(), server);
    await _type(tester, 'IdP entity ID', 'idp');
    await _type(tester, 'IdP SSO URL', 'https://idp.example.com/sso');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    await _confirm(tester, 'Save');
    expect(writes(server), [
      'PUT /api/saml/config {"idp_entity_id":"idp",'
          '"idp_sso_url":"https://idp.example.com/sso","enabled":false}',
    ]);
  });

  testWidgets('connecting Tally sends the gateway details', (tester) async {
    final server = settingsServer()
      ..replies['/api/accounting/connection'] = {'live': true};
    await pumpScreen(tester, const AccountingScreen(), server);
    await _type(
      tester,
      'Tally URL (leave blank for stub)',
      'http://tally.local:9000',
    );
    await tapVisible(tester, find.text('Connect'));
    await _confirm(tester, 'Connect');
    expect(writes(server), [
      'PUT /api/accounting/connection {"provider":"tally",'
          '"tally_url":"http://tally.local:9000","tally_company_name":""}',
    ]);
    expect(find.text('Connected Tally (Live)'), findsOneWidget);
  });

  testWidgets('e-invoice sends secrets only when typed', (tester) async {
    final server = settingsServer();
    await pumpScreen(tester, const EinvoiceScreen(), server);
    await _type(tester, 'Username', 'u1');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Save'));
    await _confirm(tester, 'Save');
    expect(writes(server), [
      'PUT /api/einvoice/connection '
          '{"base_url":"","username":"u1","client_id":""}',
    ]);
  });

  testWidgets('a territory and a rule are created', (tester) async {
    final server = settingsServer();
    await pumpScreen(tester, const TerritoriesScreen(), server);
    await _type(tester, 'Territory name', 'South');
    await tapVisible(
      tester,
      find.widgetWithText(FilledButton, 'Create territory'),
    );
    // Let the confirmation at the bottom go away.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _type(tester, 'Match value', 'Roofing');
    await tapVisible(tester, find.text('Add rule'));
    final id = sample('territories')['items'][0]['id'];
    expect(writes(server), [
      'POST /api/territories {"name":"South","team_id":1,"priority":100}',
      'POST /api/territories/$id/rules '
          '{"match_field":"service_type","match_value":"Roofing"}',
    ]);
  });

  testWidgets('a scoring rule is added', (tester) async {
    final server = settingsServer();
    await pumpScreen(tester, const ScoringScreen(), server);
    await _type(tester, 'Value', 'Referral');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Add rule'));
    expect(writes(server), [
      'POST /api/scoring/rules {"entity_type":"lead","field":"source",'
          '"operator":"eq","value":"Referral","points":10}',
    ]);
  });

  testWidgets('my data is shared as a JSON file', (tester) async {
    final shared = <String>[];
    await pumpScreen(
      tester,
      ProviderScope(
        overrides: [
          textFileSharerProvider.overrideWithValue(
            (name, mime, text) async => shared.add('$name $mime $text'),
          ),
        ],
        child: const PrivacyScreen(),
      ),
      settingsServer(),
      role: AppRole.sales,
    );
    await tapVisible(tester, find.text('Download my data'));
    expect(shared.single, startsWith('my-data.json application/json'));
    expect(shared.single, contains('"subject_type": "user"'));
  });

  testWidgets('a custom field is created with its options', (tester) async {
    final server = settingsServer();
    await pumpScreen(tester, const CustomFieldsScreen(), server);
    await _type(tester, 'Field name', 'Roof type');
    await _type(tester, 'Field key', 'roof_type');
    await tapVisible(tester, find.text('Text'));
    await tester.tap(find.text('Picklist').last);
    await tester.pumpAndSettle();
    await _type(tester, 'Options, comma separated', 'Flat, Pitched');
    await tapVisible(tester, find.text('Add'));
    expect(writes(server), [
      'POST /api/custom-fields {"entity_type":"lead","name":"Roof type",'
          '"field_key":"roof_type","field_type":"picklist",'
          '"options":["Flat","Pitched"]}',
    ]);
  });

  testWidgets('a module record sends only the filled fields', (tester) async {
    final server = settingsServer();
    await pumpScreen(
      tester,
      const ModuleRecordsScreen(slug: 'sites'),
      server,
      role: AppRole.sales,
    );
    await _type(tester, 'Title', 'New site');
    await tapVisible(tester, find.widgetWithText(FilledButton, 'Add'));
    final id = sample('modules')['items'][0]['id'];
    expect(writes(server), [
      'POST /api/modules/$id/records {"title":"New site","values":{}}',
    ]);
  });

  testWidgets('requiring 2FA and running reminders ask first', (tester) async {
    final server = AdminServer({
      ...samples,
      '/api/admin/settings': fixture('admin_settings'),
    })..replies['/api/reminders/run'] = {'tasks': 2, 'follow_ups': 1};
    await pumpScreen(tester, const AdminSettingsScreen(), server);
    await tapVisible(tester, find.text('Send due reminders now'));
    await _confirm(tester, 'Send');
    expect(
      find.text('Sent 2 task and 1 follow-up reminder(s).'),
      findsOneWidget,
    );
    await tapVisible(tester, find.text('Require 2FA for all members'));
    expect(server.writes, hasLength(1));
    await _confirm(tester, 'Require 2FA');
    expect(writes(server), [
      'POST /api/reminders/run',
      'PATCH /api/company/security {"require_2fa":true}',
    ]);
  });

  testWidgets('the softphone number is saved with the team', (tester) async {
    final server = AdminServer({
      '/api/admin/users/3': fixture('admin_user'),
      '/api/admin/teams': fixture('admin_teams'),
    });
    await pumpScreen(tester, const AdminUserDetailScreen(userId: 3), server);
    await _type(tester, 'Personal Twilio number', '+919000000000');
    await tapVisible(tester, find.text('Save softphone'));
    expect(writes(server), [
      'PUT /api/admin/users/3 {"twilio_phone_number":"+919000000000",'
          '"twilio_ring_mobile":true,"team_id":1}',
    ]);
  });

  testWidgets('a signup is approved into a chosen role', (tester) async {
    final server = AdminServer({
      '/api/admin/approvals': fixture('admin_approvals'),
      '/api/admin/transfer-requests': fixture('admin_transfers'),
      '/api/admin/teams': fixture('admin_teams'),
    });
    await pumpScreen(tester, const AdminApprovalsScreen(), server);
    await tapVisible(tester, find.text('Approve'));
    await tester.tap(_inDialog(find.text('Sales')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Manager').last);
    await tester.pumpAndSettle();
    await _confirm(tester, 'Approve');
    expect(writes(server), [
      'POST /api/admin/approvals/9/approve',
      'PUT /api/admin/users/9 {"role":"manager","team_id":0}',
    ]);
  });

  testWidgets('changing the manager removes one and adds the other', (
    tester,
  ) async {
    final users = fixture('admin_users') as Map<String, dynamic>;
    (users['users'] as List).first
      ..['user_id'] = 40
      ..['name'] = 'Next Manager';
    users['total'] = 2;
    final server = AdminServer({
      '/api/admin/teams/1': fixture('admin_team'),
      '/api/admin/users': users,
    });
    await pumpScreen(tester, const AdminTeamDetailScreen(teamId: 1), server);
    await tapVisible(tester, find.text('Change manager'));
    await tester.tap(find.text('Next Manager'));
    await tester.pumpAndSettle();
    expect(
      _inDialog(find.textContaining('Next Manager replaces QA Manager')),
      findsOneWidget,
    );
    await _confirm(tester, 'Change');
    expect(writes(server), [
      'DELETE /api/admin/teams/1/members/2',
      'POST /api/admin/teams/1/members {"user_id":40}',
    ]);
  });

  testWidgets('reassigning joins the new team, then leaves the old', (
    tester,
  ) async {
    final hierarchy = fixture('admin_hierarchy') as Map<String, dynamic>;
    (hierarchy['teams'] as List).add({
      'id': 2,
      'name': 'QA Beta',
      'manager': {'id': 8, 'name': 'Beta Boss'},
      'members': <Object?>[],
      'member_count': 1,
    });
    final server = AdminServer({'/api/admin/hierarchy': hierarchy});
    await pumpScreen(tester, const AdminHierarchyScreen(), server);
    await tapVisible(tester, find.byTooltip('Reassign QA Sales'));
    await tester.tap(_inDialog(find.text('Select team')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Beta').last);
    await tester.pumpAndSettle();
    await _confirm(tester, 'Reassign');
    expect(writes(server), [
      'POST /api/admin/teams/2/members {"user_id":3}',
      'DELETE /api/admin/teams/1/members/3',
      'PUT /api/admin/users/3 {"team_id":2,"manager_id":8}',
    ]);
  });

  testWidgets('a leave request carries its type', (tester) async {
    final server = AdminServer({'/api/leaves': fixture('leaves')});
    await pumpScreen(
      tester,
      const LeaveSettingsScreen(),
      server,
      role: AppRole.sales,
    );
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Annual Leave'));
    await tester.tap(find.text('Sick Leave').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Submit request'));
    expect((server.writes.single.body as Map)['reason'], 'Sick');
  });

  testWidgets('the admin has no leave request button, like the web', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const LeaveSettingsScreen(),
      AdminServer({'/api/leaves': fixture('leaves')}),
    );
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('new recovery codes are shown once', (tester) async {
    final server =
        AdminServer({
            '/api/auth/2fa/status': {
              'enabled': true,
              'recovery_codes_remaining': 3,
            },
          })
          ..replies['/api/auth/2fa/recovery-codes/regenerate'] = {
            'recovery_codes': ['AAAA-1111'],
          };
    await pumpScreen(tester, const TwoFactorSettingsScreen(), server);
    expect(find.text('3 recovery code(s) remaining.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'secret-password');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Regenerate recovery codes'));
    await _confirm(tester, 'Regenerate');
    expect(find.text('AAAA-1111'), findsOneWidget);
    await tapVisible(tester, find.text("I've saved these codes"));
    expect(find.text('AAAA-1111'), findsNothing);
  });

  testWidgets('the sandbox sign-in is shown once', (tester) async {
    final server = settingsServer()
      ..replies['/api/sandbox'] = sample('sandbox_created');
    await pumpScreen(tester, const SandboxScreen(), server);
    await tapVisible(tester, find.text('Create sandbox'));
    await _confirm(tester, 'Create sandbox');
    expect(writes(server), ['POST /api/sandbox']);
    expect(find.text('not-a-real-password'), findsOneWidget);
    await _confirm(tester, 'Done');
    expect(find.text('not-a-real-password'), findsNothing);
  });

  testWidgets('destroying a sandbox names it', (tester) async {
    final server = AdminServer({'/api/sandbox': sample('sandbox')});
    await pumpScreen(tester, const SandboxScreen(), server);
    await tapVisible(tester, find.text('Destroy sandbox'));
    expect(
      _inDialog(find.textContaining('Manual QA Co (Sandbox)')),
      findsOneWidget,
    );
    await _confirm(tester, 'Destroy sandbox');
    expect(writes(server), ['DELETE /api/sandbox']);
  });

  testWidgets('More lists the custom modules', (tester) async {
    await pumpScreen(tester, const MoreScreen(), settingsServer());
    await tester.scrollUntilVisible(
      find.text('Sites'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Custom modules'), findsOneWidget);
  });
}
