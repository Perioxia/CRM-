import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/profile/presentation/delete_account_dialog.dart';
import 'package:perioxia_crm/features/profile/presentation/profile_screen.dart';

import '../net/fake_server.dart';
import 'harness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('signing out after deletion', () {
    Future<(FakeServer, AuthStatus, Object?)> delete(Reply reply) async {
      storeTokens();
      final server = FakeServer()
        ..handler = (call) async =>
            call.path == '/api/auth/delete-account' ? reply : null;
      final container = containerFor(server);
      await settled(container);
      Object? failure;
      try {
        await container.read(authProvider.notifier).deleteAccount('secret');
      } catch (error) {
        failure = error;
      }
      return (server, container.read(authProvider).status, failure);
    }

    test('sends the password and forgets the session', () async {
      final (server, status, failure) = await delete((
        200,
        {'message': 'done'},
      ));

      expect(failure, isNull);
      expect(
        server.to('/api/auth/delete-account').single.body,
        '{"password":"secret"}',
      );
      expect(status, AuthStatus.unauthenticated);
      expect(await stored('refresh_token'), isNull);
    });

    test('a refusal keeps the session', () async {
      final (_, status, failure) = await delete((
        400,
        {'detail': 'Password is incorrect'},
      ));

      expect(errorMessage(failure!), 'Password is incorrect');
      expect(status, AuthStatus.authenticated);
      expect(await stored('refresh_token'), 'refresh-1');
    });
  });

  testWidgets('profile offers deletion and needs a password', (tester) async {
    await pumpScreen(
      tester,
      const ProfileScreen(),
      AdminServer(),
      role: AppRole.sales,
    );

    await tapVisible(tester, find.text('Delete account'));

    expect(find.byType(DeleteAccountDialog), findsOneWidget);
    final submit = find.widgetWithText(FilledButton, 'Delete account');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);
    await tester.enterText(find.byType(TextField), 'secret');
    await tester.pump();
    expect(tester.widget<FilledButton>(submit).onPressed, isNotNull);
  });
}
