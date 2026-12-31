import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/features/company_admin/presentation/custom_fields_screen.dart';
import 'package:perioxia_crm/features/modules/presentation/module_records_screen.dart';
import 'package:perioxia_crm/features/modules/presentation/modules_screen.dart';
import 'package:perioxia_crm/features/modules/presentation/modules_settings_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/accounting_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/api_keys_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/einvoice_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/marketplace_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/predictions_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/privacy_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/sandbox_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/scoring_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/sso_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/territories_screen.dart';
import 'package:perioxia_crm/features/settings/presentation/webhooks_screen.dart';

import '../admin/harness.dart';
import 'support.dart';

/// Screen, the path of its main load, and a text its data shows.
const _screens = <String, (Widget, String, String)>{
  'api keys': (ApiKeysScreen(), '/api/api-keys', 'qa fixture'),
  'webhooks': (
    WebhooksScreen(),
    '/api/webhooks/endpoints',
    'https://example.com/hooks/fixture',
  ),
  'sso': (SsoScreen(), '/api/saml/config', 'BGP'),
  'accounting': (
    AccountingScreen(),
    '/api/accounting/connection',
    'Connected (Tally)',
  ),
  'e-invoice': (EinvoiceScreen(), '/api/einvoice/connection', 'Base URL'),
  'territories': (TerritoriesScreen(), '/api/territories', 'Fixture North'),
  'sandbox': (SandboxScreen(), '/api/sandbox', 'Create sandbox'),
  'scoring': (ScoringScreen(), '/api/scoring/rules', 'Source = Website'),
  'predictions': (
    PredictionsScreen(),
    '/api/predictions/models',
    'Sahyadri Clinic',
  ),
  'marketplace': (
    MarketplaceScreen(),
    '/api/marketplace/apps',
    'Lead & deal scoring',
  ),
  'modules': (ModulesScreen(), '/api/modules', 'Sites'),
  'module settings': (
    ModulesSettingsScreen(),
    '/api/modules',
    'Kind (kind, Picklist)',
  ),
  'module records': (
    ModuleRecordsScreen(slug: 'sites'),
    '/api/modules',
    'Andheri flat',
  ),
  'privacy': (PrivacyScreen(), '/api/privacy/retention', 'Download my data'),
  'custom fields': (CustomFieldsScreen(), '/api/custom-fields', 'qa_738920'),
};

void main() {
  for (final MapEntry(key: name, value: (screen, path, shows))
      in _screens.entries) {
    group(name, () {
      testWidgets('loading then data', (tester) async {
        final server = settingsServer()..gate = Completer<void>();
        await pumpScreen(tester, screen, server, settle: false);
        expect(
          find.byWidgetPredicate((w) => w is ProgressIndicator),
          findsWidgets,
        );
        server.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.textContaining(shows), findsWidgets);
      });

      testWidgets('shows the server error with a retry', (tester) async {
        final server = settingsServer()
          ..failures[path] = (403, 'Not allowed for you');
        await pumpScreen(tester, screen, server);
        expect(find.text('Not allowed for you'), findsOneWidget);
        server.failures.clear();
        await tapVisible(tester, find.text('Retry'));
        expect(find.textContaining(shows), findsWidgets);
      });

      testWidgets('fits in Hindi on a dark theme', (tester) async {
        await pumpScreen(
          tester,
          screen,
          settingsServer(),
          locale: const Locale('hi'),
          theme: AppTheme.dark,
        );
        expect(tester.takeException(), isNull);
      });
    });
  }

  testWidgets('a key the screen needs is missing: error, not an empty list', (
    tester,
  ) async {
    final server = AdminServer({'/api/api-keys': <String, Object?>{}});
    await pumpScreen(tester, const ApiKeysScreen(), server);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('No live API keys yet.'), findsNothing);
  });

  testWidgets('a sales user sees no retention controls', (tester) async {
    final server = settingsServer();
    await pumpScreen(
      tester,
      const PrivacyScreen(),
      server,
      role: AppRole.sales,
    );
    expect(find.text('Retention'), findsNothing);
    expect(server.sent, isEmpty);
  });

  testWidgets('an unknown module says so', (tester) async {
    await pumpScreen(
      tester,
      const ModuleRecordsScreen(slug: 'nope'),
      settingsServer(),
    );
    expect(find.text('Module not found.'), findsOneWidget);
  });
}
