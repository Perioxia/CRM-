import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/auth/presentation/accept_invite_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/forgot_password_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/login_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/mfa_setup_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/mfa_verify_screen.dart';
import 'package:perioxia_crm/features/auth/presentation/signup_screen.dart';

import 'harness.dart';

const _screens = <String, Widget>{
  'login': LoginScreen(),
  'signup': SignupScreen(),
  'forgot password': ForgotPasswordScreen(),
  'accept invite': AcceptInviteScreen(token: 't'),
  'two-factor code': MfaVerifyScreen(),
  'two-factor setup': MfaSetupScreen(),
};

void main() {
  for (final MapEntry(key: name, value: screen) in _screens.entries) {
    testWidgets('$name fits a small phone in Hindi', (tester) async {
      await pumpScreen(
        tester,
        screen,
        AdminServer(),
        locale: const Locale('hi'),
        theme: AppTheme.dark,
      );
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the one-time code form fits too', (tester) async {
    await pumpScreen(
      tester,
      const LoginScreen(),
      AdminServer(),
      locale: const Locale('hi'),
    );
    await tapVisible(tester, find.text('OTP लॉगिन'));
    expect(find.text('कोड भेजें'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
