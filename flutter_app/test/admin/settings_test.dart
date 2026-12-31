import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/settings/presentation/notification_preferences_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_screen.dart';

import 'harness.dart';

const _path = '/api/notifications/preferences';

void main() {
  group('notification categories', () {
    testWidgets('lists the sample categories and mutes one', (tester) async {
      final server = AdminServer({_path: fixture('preferences')});
      await pumpScreen(
        tester,
        const NotificationPreferencesScreen(),
        server,
        role: AppRole.sales,
      );
      // `general` cannot be muted, so it has no switch.
      expect(find.byType(SwitchListTile), findsOneWidget);
      await tapVisible(tester, find.text('Tasks'));
      final write = server.writes.single;
      expect(write.method, 'PUT');
      expect(write.path, _path);
      expect(write.body, {
        'muted_categories': ['tasks'],
      });
    });

    for (final key in ['available_categories', 'muted_categories']) {
      testWidgets('shows the error state when $key is gone', (tester) async {
        final broken = fixture('preferences') as Map<String, dynamic>
          ..remove(key);
        await pumpScreen(
          tester,
          const NotificationPreferencesScreen(),
          AdminServer({_path: broken}),
          role: AppRole.sales,
        );
        expect(find.byType(SwitchListTile), findsNothing);
        expect(
          find.text('Something went wrong. Please try again.'),
          findsOneWidget,
        );
        expect(find.text('Retry'), findsOneWidget);
      });
    }
  });

  testWidgets('a password change sends both passwords', (tester) async {
    final server = AdminServer();
    await pumpScreen(tester, const SettingsScreen(), server);
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'old-password');
    await tester.enterText(fields.at(1), 'new-password-1');
    await tester.enterText(fields.at(2), 'new-password-1');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Update Password'));
    expect(server.writes.single.path, '/api/auth/change-password');
    expect(server.writes.single.body, {
      'current_password': 'old-password',
      'new_password': 'new-password-1',
    });
  });
}
