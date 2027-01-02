import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/repositories/leave_repository.dart';
import 'package:perioxia_crm/features/auth/presentation/two_factor_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_approvals_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_hierarchy_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_settings_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_team_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_teams_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_user_detail_screen.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_users_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_company_detail_screen.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/crm_platform_pending_screen.dart';
import 'package:perioxia_crm/features/leaves/presentation/leave_settings_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/manager_leads_list_screen.dart';
import 'package:perioxia_crm/features/manager/presentation/team_screen.dart';
import 'package:perioxia_crm/features/md/presentation/md_employee_detail_screen.dart';

import 'harness.dart';

AdminServer _server(Map<String, String> responses) => AdminServer({
  for (final entry in responses.entries) entry.key: fixture(entry.value),
});

/// `METHOD path?query body` of everything that changed something.
List<String> _writes(AdminServer server) => [
  for (final call in server.writes)
    [
      call.method,
      call.query.isEmpty ? call.path : '${call.path}?${call.query}',
      if (call.body != null) '${call.body}',
    ].join(' '),
];

Finder _inDialog(String text) =>
    find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

Future<void> _confirm(WidgetTester tester, String button) async {
  await tester.tap(_inDialog(button).last);
  await tester.pumpAndSettle();
}

const _userRoutes = {
  '/api/admin/users/3': 'admin_user',
  '/api/admin/teams': 'admin_teams',
};

void main() {
  group('user detail', () {
    Future<AdminServer> open(WidgetTester tester) async {
      final server = _server(_userRoutes);
      await pumpScreen(tester, const AdminUserDetailScreen(userId: 3), server);
      return server;
    }

    testWidgets('disable names the person and sends only when confirmed', (
      tester,
    ) async {
      final server = await open(tester);
      await tapVisible(tester, find.text('Disable'));
      expect(
        _inDialog(
          'QA Sales (qa-sales@manualtest.local) can no longer sign in.',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Cancel');
      expect(server.writes, isEmpty);
      await tapVisible(tester, find.text('Disable'));
      await _confirm(tester, 'Disable');
      expect(_writes(server), ['POST /api/admin/users/3/disable']);
      expect(find.text('Done'), findsOneWidget);
    });

    testWidgets('delete names the person and shows why it was refused', (
      tester,
    ) async {
      final server = await open(tester);
      server.failures['/api/admin/users/3'] = (400, '1 lead must be moved');
      await tapVisible(tester, find.text('Delete user'));
      expect(
        _inDialog(
          'QA Sales (qa-sales@manualtest.local) is deleted. This cannot be undone.',
        ),
        findsOneWidget,
      );
      server.sent.clear();
      await _confirm(tester, 'Delete user');
      expect(_writes(server), ['DELETE /api/admin/users/3']);
      expect(find.text('1 lead must be moved'), findsOneWidget);
    });

    testWidgets('a role change keeps the team id', (tester) async {
      final server = await open(tester);
      await tapVisible(tester, find.text('Sales'));
      await tester.tap(find.text('Manager').last);
      await tester.pumpAndSettle();
      expect(
        _inDialog('QA Sales changes from Sales to Manager.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Change');
      expect(_writes(server), [
        'PUT /api/admin/users/3 {role: manager, team_id: 1}',
      ]);
    });

    testWidgets('no team is sent as 0', (tester) async {
      final server = await open(tester);
      await tapVisible(tester, find.text('QA Alpha'));
      await tester.tap(find.text('No team').last);
      await tester.pumpAndSettle();
      await _confirm(tester, 'Change');
      expect(_writes(server), ['PUT /api/admin/users/3 {team_id: 0}']);
    });

    testWidgets('your own account cannot be disabled or deleted', (
      tester,
    ) async {
      // The signed-in test user has id 1.
      final own = fixture('admin_user') as Map<String, dynamic>..['id'] = 1;
      final server = _server(_userRoutes)..routes['/api/admin/users/1'] = own;
      await pumpScreen(tester, const AdminUserDetailScreen(userId: 1), server);
      await tester.drag(find.byType(ListView), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(find.textContaining('This is your own account'), findsOneWidget);
      expect(find.text('Disable'), findsNothing);
      expect(find.text('Delete user'), findsNothing);
    });
  });

  group('users', () {
    testWidgets('an invite is sent with the typed details', (tester) async {
      final server = _server({
        '/api/admin/users': 'admin_users',
        '/api/admin/invites': 'admin_invites',
        '/api/admin/teams': 'admin_teams',
      });
      await pumpScreen(tester, const AdminUsersScreen(), server);
      await tester.tap(find.byTooltip('Invite member'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Send invite'));
      expect(server.writes, isEmpty);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'new@example.com');
      await tester.enterText(fields.at(1), 'New Person');
      await tester.enterText(fields.at(2), '9000000000');
      await tapVisible(tester, find.text('Send invite'));
      expect(_writes(server), [
        'POST /api/admin/invites {email: new@example.com, full_name: New Person, phone: 9000000000, role: sales}',
      ]);
      expect(find.text('Invite sent'), findsOneWidget);
    });

    testWidgets('cancelling an invite names who it was for', (tester) async {
      final invites = fixture('admin_invites') as Map<String, dynamic>;
      (invites['invites'] as List).first['status'] = 'pending';
      final server = _server({'/api/admin/users': 'admin_users'})
        ..routes['/api/admin/invites'] = invites;
      await pumpScreen(tester, const AdminUsersScreen(), server);
      await tester.tap(find.text('Invites'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Cancel invite'));
      expect(
        _inDialog(
          'The invite for Temp md (qa-temp-adm-md@example.com) stops working.',
        ),
        findsOneWidget,
      );
      await _confirm(tester, 'Cancel invite');
      final id = (invites['invites'] as List).first['id'];
      expect(_writes(server), ['DELETE /api/admin/invites/$id']);
    });
  });

  testWidgets('a new team is created by name', (tester) async {
    final server = _server({'/api/admin/teams': 'admin_teams'});
    await pumpScreen(tester, const AdminTeamsScreen(), server);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'North');
    await _confirm(tester, 'Create');
    expect(_writes(server), ['POST /api/admin/teams {name: North}']);
  });

  group('team detail', () {
    testWidgets('removing a member names the person and the team', (
      tester,
    ) async {
      final server = _server({'/api/admin/teams/1': 'admin_team'});
      await pumpScreen(tester, const AdminTeamDetailScreen(teamId: 1), server);
      await tapVisible(tester, find.byTooltip('Remove QA Admin'));
      expect(_inDialog('Remove QA Admin from QA Alpha?'), findsOneWidget);
      await _confirm(tester, 'Remove');
      expect(_writes(server), ['DELETE /api/admin/teams/1/members/1']);
    });

    testWidgets('deleting names the team', (tester) async {
      final server = _server({'/api/admin/teams/1': 'admin_team'});
      await pumpScreen(tester, const AdminTeamDetailScreen(teamId: 1), server);
      await tapVisible(tester, find.text('Delete team'));
      expect(find.textContaining('Delete QA Alpha?'), findsOneWidget);
      await _confirm(tester, 'Delete');
      expect(_writes(server), ['DELETE /api/admin/teams/1']);
    });

    testWidgets('a picked person is added after a confirm', (tester) async {
      final server = _server({
        '/api/admin/teams/1': 'admin_team',
        '/api/admin/users': 'admin_users',
      });
      final users = fixture('admin_users') as Map<String, dynamic>;
      (users['users'] as List).first
        ..['user_id'] = 40
        ..['name'] = 'New Hire';
      // The fake ignores `skip`, so the page has to be the whole list.
      users['total'] = 2;
      server.routes['/api/admin/users'] = users;
      await pumpScreen(tester, const AdminTeamDetailScreen(teamId: 1), server);
      await tapVisible(tester, find.text('Add member'));
      await tester.tap(find.text('New Hire'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add 1'));
      await tester.pumpAndSettle();
      expect(_inDialog('Add New Hire to QA Alpha?'), findsOneWidget);
      await _confirm(tester, 'Add');
      expect(_writes(server), [
        'POST /api/admin/teams/1/members {user_id: 40}',
      ]);
    });
  });

  group('approvals', () {
    const routes = {
      '/api/admin/approvals': 'admin_approvals',
      '/api/admin/transfer-requests': 'admin_transfers',
    };

    testWidgets('approve and reject name the person', (tester) async {
      final server = _server(routes);
      await pumpScreen(tester, const AdminApprovalsScreen(), server);
      await tapVisible(tester, find.text('Approve'));
      expect(
        _inDialog('Temp Pending (pending@example.com) can sign in as Sales.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Approve');
      await tapVisible(tester, find.text('Reject'));
      expect(
        _inDialog(
          'Reject Temp Pending (pending@example.com)? The pending account is deleted.',
        ),
        findsOneWidget,
      );
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Not ours',
      );
      await _confirm(tester, 'Reject');
      expect(_writes(server), [
        'POST /api/admin/approvals/9/approve',
        'POST /api/admin/approvals/9/reject {reason: Not ours}',
      ]);
    });

    testWidgets('a transfer is decided with its comment', (tester) async {
      final server = _server(routes);
      await pumpScreen(tester, const AdminApprovalsScreen(), server);
      await tester.tap(find.text('Transfers'));
      await tester.pumpAndSettle();
      final id = (fixture('admin_transfers')['requests'] as List).first['id'];
      await tapVisible(tester, find.text('Approve'));
      expect(
        _inDialog('Move Temp mgr from Temp admin area to Temp renamed.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Approve');
      expect(_writes(server), [
        'POST /api/admin/transfer-requests/$id/approve {status: approved}',
      ]);
    });

    testWidgets('initialTab opens Transfers and role picker includes Admin', (
      tester,
    ) async {
      final server = _server(routes);
      await pumpScreen(
        tester,
        const AdminApprovalsScreen(initialTab: 'transfers'),
        server,
      );
      expect(find.text('Temp mgr'), findsOneWidget);

      await tester.tap(find.text('Signups'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Approve'));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Sales'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Admin'), findsOneWidget);
      await tester.tap(find.text('Admin').last);
      await tester.pumpAndSettle();
      await _confirm(tester, 'Cancel');
    });
  });

  testWidgets('hierarchy reassign offers all managers and sends chosen id', (
    tester,
  ) async {
    final server = AdminServer({
      '/api/admin/hierarchy': {
        'teams': [
          {
            'id': 1,
            'name': 'QA Alpha',
            'manager': {'id': 2, 'name': 'QA Manager'},
            'members': [
              {'id': 3, 'name': 'QA Sales', 'role': 'sales'},
            ],
            'member_count': 1,
          },
          {
            'id': 2,
            'name': 'QA Beta',
            'manager': {'id': 8, 'name': 'Beta Lead'},
            'members': [],
            'member_count': 0,
          },
        ],
      },
    });
    await pumpScreen(tester, const AdminHierarchyScreen(), server);
    await tapVisible(tester, find.byTooltip('Reassign QA Sales'));
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Select team'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Beta').last);
    await tester.pumpAndSettle();
    // Defaults to target team's manager.
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Beta Lead'),
      ),
      findsOneWidget,
    );
    await _confirm(tester, 'Reassign');
    expect(_writes(server), [
      'POST /api/admin/teams/2/members {user_id: 3}',
      'DELETE /api/admin/teams/1/members/3',
      'PUT /api/admin/users/3 {team_id: 2, manager_id: 8}',
    ]);
  });

  testWidgets('saving company settings sends the GSTIN under gst_number', (
    tester,
  ) async {
    final server = _server({'/api/admin/settings': 'admin_settings'});
    await pumpScreen(tester, const AdminSettingsScreen(), server);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'GSTIN'),
      '27AAAAA0000A1Z5',
    );
    // Let the field's own scroll-to-caret finish before scrolling to Save.
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Save'));
    final body = server.writes.single.body as Map;
    expect(server.writes.single.method, 'PUT');
    expect(body['gst_number'], '27AAAAA0000A1Z5');
    expect(body.containsKey('gst'), false);
    expect(body['tax_rate'], 18);
    expect(body['quote_validity_days'], 5);
    expect(body['task_reminders_enabled'], true);
  });

  group('platform', () {
    testWidgets('approve and reject name the company', (tester) async {
      final server = _server({
        '/api/platform/companies/pending': 'platform_pending',
      });
      final id = (fixture('platform_pending')['companies'] as List).first['id'];
      await pumpScreen(
        tester,
        const CrmPlatformPendingScreen(),
        server,
        role: AppRole.platformAdmin,
      );
      await tapVisible(tester, find.text('Approve'));
      expect(
        _inDialog('Temp noco Co and its waiting users become active.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Approve');
      await tapVisible(tester, find.text('Reject'));
      expect(_inDialog('Reject the signup of Temp noco Co?'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'spam');
      await _confirm(tester, 'Reject');
      expect(_writes(server), [
        'POST /api/platform/companies/$id/approve',
        'POST /api/platform/companies/$id/reject?reason=spam',
      ]);
    });

    testWidgets('suspending names the company', (tester) async {
      final company = fixture('platform_company') as Map<String, dynamic>
        ..['status'] = 'active';
      final server = AdminServer({'/api/platform/companies/2': company});
      await pumpScreen(
        tester,
        const CrmPlatformCompanyDetailScreen(companyId: 2),
        server,
        role: AppRole.platformAdmin,
      );
      await tapVisible(tester, find.text('Suspend'));
      expect(
        _inDialog('Suspend Manual QA Co? Its users lose access.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Suspend');
      expect(_writes(server), [
        'PATCH /api/platform/companies/2/status?new_status=suspended',
      ]);
    });
  });

  group('manager', () {
    const team = {
      '/api/manager/team': 'manager_team',
      '/api/manager/monitoring': 'manager_monitoring',
      '/api/teams/mine': 'teams_mine',
      '/api/manager/teams': 'manager_teams',
    };

    testWidgets('removing from the team names the person and team', (
      tester,
    ) async {
      final server = _server(team);
      await pumpScreen(
        tester,
        const TeamScreen(),
        server,
        role: AppRole.manager,
      );
      await tapVisible(tester, find.text('Roster'));
      await tapVisible(tester, find.text('Remove'));
      expect(_inDialog('Remove QA Sales from QA Alpha?'), findsOneWidget);
      await _confirm(tester, 'Remove');
      expect(_writes(server), ['DELETE /api/manager/teams/1/members/3']);
    });

    testWidgets('a transfer request carries the team and reason', (
      tester,
    ) async {
      final server = _server(team)
        ..routes['/api/manager/teams'] = {
          'teams': [
            {'id': 1, 'name': 'QA Alpha'},
            {'id': 2, 'name': 'QA Beta'},
          ],
        };
      await pumpScreen(
        tester,
        const TeamScreen(),
        server,
        role: AppRole.manager,
      );
      await tapVisible(tester, find.text('Roster'));
      await tapVisible(tester, find.text('Transfer'));
      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      expect(find.text('QA Alpha'), findsNothing);
      await tester.tap(find.text('QA Beta').last);
      await tester.enterText(find.byType(TextField), 'Moving');
      await tapVisible(tester, find.text('Submit request'));
      expect(_writes(server), [
        'POST /api/manager/transfer-request {user_id: 3, target_team_id: 2, reason: Moving}',
      ]);
    });

    testWidgets('a lead is reassigned to the chosen rep', (tester) async {
      final roster = fixture('manager_team') as Map<String, dynamic>;
      (roster['team'] as List).add({
        ...(roster['team'] as List).first as Map<String, dynamic>,
        'id': 7,
        'full_name': 'Second Rep',
      });
      final server = _server({'/api/manager/leads': 'manager_leads'})
        ..routes['/api/manager/team'] = roster;
      await pumpScreen(
        tester,
        const ManagerLeadsListScreen(),
        server,
        role: AppRole.manager,
      );
      await tapVisible(tester, find.byTooltip('Reassign Arjun Logistics 45'));
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(DropdownButtonFormField<int>),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Second Rep').last);
      await tester.pumpAndSettle();
      await _confirm(tester, 'Reassign');
      expect(_writes(server), [
        'POST /api/manager/leads/45/reassign?new_assignee_id=7',
      ]);
    });
  });

  testWidgets('an MD asks to transfer an employee', (tester) async {
    final teams = fixture('md_teams') as Map<String, dynamic>;
    (teams['teams'] as List).add({
      ...(teams['teams'] as List).first as Map<String, dynamic>,
      'id': 2,
      'name': 'QA Beta',
    });
    final server = _server({'/api/md/employee-lookup/3': 'md_employee'})
      ..routes['/api/md/teams'] = teams;
    await pumpScreen(
      tester,
      const MdEmployeeDetailScreen(userId: 3),
      server,
      role: AppRole.md,
    );
    await tapVisible(tester, find.text('Request transfer'));
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Beta').last);
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Submit request'));
    expect(_writes(server), [
      'POST /api/md/transfer-request {user_id: 3, target_team_id: 2}',
    ]);
  });

  group('leave', () {
    testWidgets('a decision names the person and the days', (tester) async {
      final server = _server({'/api/leaves': 'leaves'});
      await pumpScreen(
        tester,
        const LeaveSettingsScreen(),
        server,
        role: AppRole.manager,
      );
      await tapVisible(tester, find.text('Reject'));
      expect(
        _inDialog('QA Sales: 10 Jan 2027 to 12 Jan 2027.'),
        findsOneWidget,
      );
      await _confirm(tester, 'Reject');
      expect(_writes(server), [
        'POST /api/leaves/1/approve {status: Rejected}',
      ]);
    });

    testWidgets('nobody decides their own request', (tester) async {
      final leaves = fixture('leaves') as Map<String, dynamic>;
      (leaves['items'] as List).first['user_id'] = 1;
      await pumpScreen(
        tester,
        const LeaveSettingsScreen(),
        AdminServer({'/api/leaves': leaves}),
        role: AppRole.manager,
      );
      expect(find.text('QA Sales'), findsOneWidget);
      expect(find.text('Approve'), findsNothing);
    });

    test('the picked days are sent as those days', () async {
      final server = AdminServer();
      await adminContainer(server)
          .read(leaveRepositoryProvider)
          .request(from: DateTime(2027, 1, 10), to: DateTime(2027, 1, 12));
      expect(_writes(server), [
        'POST /api/leaves {from_date: 2027-01-10T00:00:00Z, to_date: 2027-01-12T00:00:00Z}',
      ]);
    });
  });

  testWidgets('turning two-factor off asks first', (tester) async {
    final server = AdminServer({
      '/api/auth/2fa/status': {'enabled': true, 'recovery_codes_remaining': 10},
    });
    await pumpScreen(tester, const TwoFactorSettingsScreen(), server);
    await tester.enterText(find.byType(TextField), 'secret-password');
    await tapVisible(tester, find.text('Disable 2FA'));
    expect(server.writes, isEmpty);
    await _confirm(tester, 'Disable 2FA');
    expect(_writes(server), [
      'POST /api/auth/2fa/disable {password: secret-password}',
    ]);
  });
}
