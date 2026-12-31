import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';

import 'support.dart';

const _longName =
    'Sahyadri Multispeciality Hospitals and Research Institute Private Limited';

Server _server() {
  final server = Server()..deals();
  final deal = {
    ...fixture('deal'),
    'title': _longName,
    'amount': '9999999999.00',
    'approval_status': 'pending',
  };
  server.ok('GET /api/deals/1', deal);
  server.ok('GET /api/deals/board', {
    'pipeline_id': 1,
    'open_forecast': '9999999999.00',
    'won_value': '9999999999.00',
    'stages': [
      {
        'stage_id': 1,
        'name': 'Qualification and discovery',
        'stage_total': '9999999999.00',
        'weighted_value': '9999999999.00',
        'required_fields': [
          'title',
          'amount',
          'expected_close',
          'client_id',
          'probability',
        ],
        'deals': [deal],
      },
    ],
  });
  server.ok('GET /api/deals/pipelines', {
    'items': [
      {
        'id': 1,
        'name': _longName,
        'is_default': true,
        'blueprint_enabled': true,
      },
      {'id': 2, 'name': 'Renewals'},
    ],
  });
  server.ok('GET /api/quotes/1', {
    ...fixture('quote'),
    'plan_name': _longName,
    'approval_status': 'pending',
    'sales_order_id': 3,
    'invoice_id': 4,
    'payment_url': 'https://pay.example.com/a-very-long-payment-link/123456789',
  });
  server.ok('GET /api/quote-plans', {
    'items': [
      {'id': 7, 'name': _longName, 'default_fee': '9999999.00'},
    ],
  });
  server.ok('GET /api/accounts', fixture('accounts'));
  server.ok('GET /api/accounts/1', {...fixture('account'), 'name': _longName});
  server.ok('GET /api/forecasting/report', fixture('forecast'));
  return server;
}

void main() {
  for (final (language, mode) in const [
    ('en', ThemeMode.light),
    ('hi', ThemeMode.dark),
  ]) {
    testWidgets('every screen fits 360x640 at 1.3 text: $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);

      final container = await pumpApp(tester, _server(), AppRole.md, '/start');
      await container.read(localeProvider.notifier).select(Locale(language));
      await container.read(themeModeProvider.notifier).select(mode);
      String text(String source) => translate(language, source);

      Future<void> visit(String path) async {
        router.go(path);
        await settle(tester);
        final lists = find.byType(Scrollable);
        for (var i = 0; i < 12 && lists.evaluate().isNotEmpty; i++) {
          await tester.drag(
            lists.last,
            const Offset(0, -350),
            warnIfMissed: false,
          );
          await settle(tester);
        }
        expect(tester.takeException(), isNull, reason: path);
      }

      for (final path in [
        '/deals',
        '/deals/1',
        '/accounts',
        '/accounts/1',
        '/quotes',
        '/quotes/1',
        '/quotes/new?client_id=1&deal_id=1',
        '/forecast',
      ]) {
        await visit(path);
      }

      router.go('/deals');
      await settle(tester);
      await tester.tap(find.byTooltip(text('New Deal')));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'deal form');
      await tester.tap(find.byType(CloseButton));
      await settle(tester);
      await tester.tap(find.byTooltip(text('Move to stage')).first);
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'stage sheet');

      await container.read(localeProvider.notifier).select(const Locale('en'));
    });
  }
}
