import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/auth/presentation/forgot_password_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/two_factor_settings_screen.dart';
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

  test('settingsLinks includes commerce setup items per role', () {
    Set<String> paths(AppRole role) => {
      for (final item in settingsLinks(role)) item.path,
    };
    expect(
      paths(AppRole.admin),
      containsAll(['/price-books', '/quote-plans', '/approval-settings']),
    );
    expect(
      paths(AppRole.purchase),
      containsAll(['/price-books', '/quote-plans']),
    );
    expect(paths(AppRole.purchase), isNot(contains('/approval-settings')));
    expect(paths(AppRole.sales), contains('/quote-plans'));
    expect(paths(AppRole.sales), isNot(contains('/price-books')));
    expect(paths(AppRole.platformAdmin), isEmpty);
  });

  testWidgets('SettingsScreen guards tenant-only links by role', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const SettingsScreen(),
      AdminServer(),
      role: AppRole.platformAdmin,
    );
    expect(find.text('Leave requests'), findsNothing);
    expect(find.text('Notification categories'), findsNothing);
    expect(find.text('Financial Ledgers'), findsNothing);
    expect(find.text('Two-factor authentication'), findsOneWidget);

    await pumpScreen(
      tester,
      const SettingsScreen(),
      AdminServer(),
      role: AppRole.sales,
    );
    expect(find.text('Leave requests'), findsOneWidget);
    expect(find.text('Notification categories'), findsOneWidget);
    expect(find.text('Financial Ledgers'), findsOneWidget);
  });

  testWidgets('2FA status displays confirmed_at timestamp when active', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      const TwoFactorSettingsScreen(),
      AdminServer({
        '/api/auth/2fa/status': {
          'enabled': true,
          'recovery_codes_remaining': 8,
          'confirmed_at': '2026-08-10T09:30:00Z',
        },
      }),
    );
    expect(find.textContaining('Enabled on'), findsOneWidget);
    expect(find.textContaining('2026'), findsOneWidget);
  });

  testWidgets('forgot password toggles visibility on password inputs', (
    tester,
  ) async {
    await pumpScreen(tester, const ForgotPasswordScreen(), AdminServer());
    await tester.enterText(find.byType(TextFormField).first, 'a@b.co');
    await tapVisible(tester, find.text('Send reset code'));
    final fields = find.byType(EditableText);
    expect(tester.widget<EditableText>(fields.at(2)).obscureText, isTrue);
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();
    expect(tester.widget<EditableText>(fields.at(2)).obscureText, isFalse);
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isTrue);
    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();
    expect(tester.widget<EditableText>(fields.at(3)).obscureText, isFalse);
  });
}
