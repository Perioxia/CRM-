import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';

import 'harness.dart';

const _screens = <(AppRole, String)>[
  (AppRole.sales, '/orders'),
  (AppRole.manager, '/manager-orders'),
  (AppRole.sales, '/invoices/1'),
  (AppRole.purchase, '/products'),
  (AppRole.purchase, '/products/1'),
  (AppRole.purchase, '/stock'),
  (AppRole.purchase, '/finance-ledgers'),
  (AppRole.purchase, '/finance-ledgers/stock_register'),
  (AppRole.purchase, '/purchase-sales'),
  (AppRole.purchase, '/purchase-sales/1'),
  (AppRole.purchase, '/purchase-invoices'),
  (AppRole.purchase, '/purchase-invoice/1'),
  (AppRole.purchase, '/purchase-monitoring'),
];

/// Screens reached by a button rather than a path, and each confirm step.
const _steps = <(AppRole, String, List<String>)>[
  (AppRole.sales, '/orders', ['Create Order']),
  (AppRole.purchase, '/purchase-invoices', ['New invoice']),
  (AppRole.purchase, '/products', ['Add product']),
  (AppRole.purchase, '/stock', ['Add item']),
  (AppRole.purchase, '/stock', ['Remove stock']),
  (AppRole.purchase, '/finance-ledgers/stock_register', ['Add entry']),
  (AppRole.purchase, '/purchase-sales/1', ['Approve']),
  (AppRole.purchase, '/purchase-sales/1', ['Reject']),
  (AppRole.purchase, '/purchase-invoice/1', ['Send to client']),
  (AppRole.sales, '/invoices/1', ['Payment link']),
];

void _smallPhone(WidgetTester tester) {
  tester.platformDispatcher.textScaleFactorTestValue = 1.3;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
}

/// Scrolls every vertical list to its end so lazily built rows lay out too.
Future<void> _scrollThrough(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.dragFrom(const Offset(180, 450), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
}

void main() {
  for (final (role, path) in _screens) {
    testWidgets('$path fits a small phone in Hindi, dark', (tester) async {
      _smallPhone(tester);
      await open(
        tester,
        CatalogServer(),
        role,
        path,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
        size: const Size(360, 640),
      );
      expect(tester.takeException(), isNull);
      await _scrollThrough(tester);
    });
  }

  for (final (role, path, taps) in _steps) {
    testWidgets('$path, ${taps.join(', ')}: fits a small phone', (
      tester,
    ) async {
      _smallPhone(tester);
      await open(
        tester,
        CatalogServer(),
        role,
        path,
        locale: const Locale('hi'),
        theme: AppTheme.dark,
        size: const Size(360, 640),
      );
      for (final label in taps) {
        final target = find.text(translate('hi', label));
        if (target.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            target,
            200,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tapOn(tester, target);
      }
      expect(tester.takeException(), isNull);
      await _scrollThrough(tester);
    });
  }
}
