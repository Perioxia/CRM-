import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

/// Company setup screens. The More menu and the Settings screen drop the ones
/// the role cannot open (see access_settings.dart).
List<AppMenuItem> settingsWebMenu(AppRole role) => const [
  AppMenuItem('/settings/privacy', 'Privacy', Icons.shield_outlined),
  AppMenuItem('/settings/api-keys', 'API keys', Icons.key_outlined),
  AppMenuItem('/settings/webhooks', 'Outbound webhooks', Icons.webhook),
  AppMenuItem('/settings/sso', 'SAML SSO', Icons.vpn_key_outlined),
  AppMenuItem('/settings/territories', 'Territories', Icons.place_outlined),
  AppMenuItem(
    '/settings/scoring',
    'Lead & deal scoring',
    Icons.track_changes_outlined,
  ),
  AppMenuItem(
    '/settings/predictions',
    'Predictive AI',
    Icons.psychology_outlined,
  ),
  AppMenuItem(
    '/settings/accounting',
    'Tally / QuickBooks',
    Icons.account_balance_outlined,
  ),
  AppMenuItem(
    '/settings/einvoice',
    'GST e-invoice (IRN)',
    Icons.description_outlined,
  ),
  AppMenuItem('/settings/modules', 'Manage modules', Icons.layers_outlined),
  AppMenuItem('/settings/marketplace', 'Marketplace', Icons.store_outlined),
  AppMenuItem('/settings/sandbox', 'Sandbox', Icons.science_outlined),
];
