import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/softphone/softphone_call_button.dart';
import 'package:perioxia_crm/features/softphone/softphone_controller.dart';
import 'package:perioxia_crm/features/softphone/softphone_host.dart';

import '../admin/harness.dart';
import 'support.dart';

/// The call button under the host that the app wraps every screen in, on a
/// 360x640 phone with large text.
Future<Phone> _pump(
  WidgetTester tester,
  AdminServer server, {
  String? toPhone = '9800000002',
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);

  final phone = softphone(server);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: SoftphoneCallButton(leadId: 7, toPhone: toPhone, label: 'Asha'),
        ),
      ),
      GoRoute(
        path: '/settings/telephony',
        builder: (_, _) => const Scaffold(body: Text('telephony settings')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: phone.container,
      child: MaterialApp.router(
        theme: AppTheme.light,
        locale: locale,
        supportedLocales: supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: router,
        builder: (_, child) => SoftphoneHost(child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return phone;
}

void main() {
  testWidgets('without Twilio it points to the settings', (tester) async {
    final server = phoneServer();
    (server.routes['/api/telephony/connection']
            as Map)['twilio']['configured'] =
        false;
    await _pump(tester, server);
    expect(find.text('Twilio is not configured yet.'), findsOneWidget);
    await tester.tap(find.text('Open Telephony settings'));
    await tester.pumpAndSettle();
    expect(find.text('telephony settings'), findsOneWidget);
  });

  testWidgets('waits for the phone to register, then calls and hangs up', (
    tester,
  ) async {
    final phone = await _pump(tester, phoneServer());
    expect(find.text('Connecting phone…'), findsOneWidget);
    final engine = phone.engines.single..emit('registered');
    await tester.pump();

    await tester.tap(find.text('Call from CRM'));
    await tester.pumpAndSettle();
    expect(find.text('Asha'), findsOneWidget);
    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.text('In a call…'), findsOneWidget);

    engine.emit('accept');
    await tester.pump(const Duration(seconds: 65));
    expect(find.text('On call · 1:05'), findsOneWidget);
    await tester.tap(find.text('Mute'));
    await tester.pumpAndSettle();
    expect(find.text('Unmute'), findsOneWidget);

    await tester.tap(find.text('End'));
    await tester.pumpAndSettle();
    expect(engine.commands.last, 'hangup');
    expect(find.text('Call from CRM'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an incoming call can be accepted, in Hindi', (tester) async {
    final phone = await _pump(
      tester,
      phoneServer(),
      locale: const Locale('hi'),
    );
    final engine = phone.engines.single
      ..emit('registered')
      ..emit('incoming', from: '+919800000009');
    await tester.pumpAndSettle();
    expect(find.text('+919800000009'), findsOneWidget);
    expect(find.text('कॉल आ रही है'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('स्वीकार करें'));
    await tester.pumpAndSettle();
    expect(engine.commands.last, 'accept');
  });

  testWidgets('a softphone error can be dismissed', (tester) async {
    final phone = await _pump(tester, phoneServer());
    phone.engines.single.emit('deviceError', message: 'Socket closed');
    await tester.pumpAndSettle();
    expect(find.text('Softphone: Socket closed'), findsOneWidget);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Socket closed'), findsNothing);
    expect(phone.container.read(softphoneProvider).error, isEmpty);
  });

  testWidgets('a lead without a number cannot be called', (tester) async {
    final phone = await _pump(tester, phoneServer(), toPhone: null);
    phone.engines.single.emit('registered');
    await tester.pump();
    expect(find.text('Add a phone number first'), findsOneWidget);
  });
}
