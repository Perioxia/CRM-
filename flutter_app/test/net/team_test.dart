import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/team/team_providers.dart';
import 'package:perioxia_crm/features/team/team_switcher.dart';

import 'fake_server.dart';

FakeServer _server({List<Map<String, Object>>? teams, int? active = 1}) {
  final rows = teams ??
      [
        {'id': 1, 'name': 'QA Alpha'},
        {'id': 2, 'name': 'QA Beta'},
      ];
  return FakeServer()
    ..handler = (call) async => call.path == '/api/teams/mine'
        ? (200, {'teams': rows, 'active_team_id': active})
        : null;
}

void main() {
  Future<ProviderContainer> signedIn(FakeServer server) async {
    final container = containerFor(server);
    await settled(container);
    server.calls.clear();
    return container;
  }

  setUp(storeTokens);

  test('starts on the server team and sends it with later requests', () async {
    final server = _server(active: 2);
    final container = await signedIn(server);
    container.listen(myTeamsProvider, (_, _) {});

    final mine = await container.read(myTeamsProvider.future);

    expect(mine.activeTeam!.name, 'QA Beta');
    expect(await stored('active_team_id'), '2');
  });

  test('switching reloads with the chosen team', () async {
    final server = _server();
    final container = await signedIn(server);
    container.listen(myTeamsProvider, (_, _) {});
    await container.read(myTeamsProvider.future);

    await container.read(myTeamsProvider.notifier).select(2);
    final mine = await container.read(myTeamsProvider.future);

    expect(mine.activeTeamId, 2);
    expect(server.to('/api/teams/mine').last.team, '2');
  });

  test('a stored team the user left is replaced', () async {
    await const FlutterSecureStorage()
        .write(key: 'active_team_id', value: '9');
    final container = await signedIn(_server());
    container.listen(myTeamsProvider, (_, _) {});

    final mine = await container.read(myTeamsProvider.future);

    expect(mine.activeTeamId, 1);
    expect(await stored('active_team_id'), '1');
  });

  Future<void> pumpSwitcher(WidgetTester tester, FakeServer server) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = containerFor(server);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: Consumer(
          builder: (_, ref, _) {
            ref.watch(authProvider);
            return Scaffold(
                appBar: AppBar(actions: const [TeamSwitcher()]));
          },
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('switches team from the menu', (tester) async {
    final server = _server();
    await pumpSwitcher(tester, server);
    expect(find.text('QA Alpha'), findsOneWidget);

    await tester.tap(find.text('QA Alpha'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('QA Beta'));
    await tester.pumpAndSettle();

    expect(find.text('QA Beta'), findsOneWidget);
    expect(server.to('/api/teams/mine').last.team, '2');
  });

  testWidgets('says when there is no team', (tester) async {
    await pumpSwitcher(tester, _server(teams: [], active: null));

    expect(find.text('No team'), findsOneWidget);
  });

  testWidgets('offers a retry when teams cannot load', (tester) async {
    var fail = true;
    final server = FakeServer()
      ..handler = (call) async => call.path != '/api/teams/mine'
          ? null
          : fail
              ? (500, {'detail': 'boom'})
              : (200, {
                  'teams': [
                    {'id': 1, 'name': 'QA Alpha'}
                  ],
                  'active_team_id': 1,
                });
    await pumpSwitcher(tester, server);
    expect(find.byType(PopupMenuButton<int>), findsNothing);

    fail = false;
    await tester.tap(find.byIcon(Icons.sync_problem));
    await tester.pumpAndSettle();

    expect(find.text('QA Alpha'), findsOneWidget);
  });
}
