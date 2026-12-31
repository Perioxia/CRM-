import 'package:go_router/go_router.dart';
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

GoRoute _screen(String path, GoRouterWidgetBuilder builder) =>
    GoRoute(path: path, builder: builder);

List<RouteBase> get settingsWebRoutes => [
  _screen('/settings/privacy', (_, _) => const PrivacyScreen()),
  _screen('/settings/api-keys', (_, _) => const ApiKeysScreen()),
  _screen('/settings/webhooks', (_, _) => const WebhooksScreen()),
  _screen('/settings/sso', (_, _) => const SsoScreen()),
  _screen('/settings/accounting', (_, _) => const AccountingScreen()),
  _screen('/settings/einvoice', (_, _) => const EinvoiceScreen()),
  _screen('/settings/territories', (_, _) => const TerritoriesScreen()),
  _screen('/settings/sandbox', (_, _) => const SandboxScreen()),
  _screen('/settings/scoring', (_, _) => const ScoringScreen()),
  _screen('/settings/predictions', (_, _) => const PredictionsScreen()),
  _screen('/settings/marketplace', (_, _) => const MarketplaceScreen()),
  _screen('/settings/modules', (_, _) => const ModulesSettingsScreen()),
  _screen(
    '/admin-settings/custom-fields',
    (_, _) => const CustomFieldsScreen(),
  ),
  GoRoute(
    path: '/modules',
    builder: (_, _) => const ModulesScreen(),
    routes: [
      GoRoute(
        path: ':slug',
        builder: (_, state) =>
            ModuleRecordsScreen(slug: state.pathParameters['slug']!),
      ),
    ],
  ),
];
