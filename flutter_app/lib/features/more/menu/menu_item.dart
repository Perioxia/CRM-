import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/admin_menu.dart';
import 'package:perioxia_crm/features/more/menu/catalog_menu.dart';
import 'package:perioxia_crm/features/more/menu/crm_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/commerce_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/insights_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/outreach_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/settings_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/public_web_menu.dart';
import 'package:perioxia_crm/features/more/menu/inbox_menu.dart';
import 'package:perioxia_crm/features/more/menu/pipeline_menu.dart';
import 'package:perioxia_crm/features/more/menu/sales_menu.dart';

class AppMenuItem {
  const AppMenuItem(this.path, this.label, this.icon);

  final String path;

  /// English source string; translated by the menu.
  final String label;
  final IconData icon;
}

/// The More menu for [role]. Items the router would refuse are dropped here, so
/// area menus only need `if`s for items that are reachable but not listed.
List<({String title, List<AppMenuItem> items})> menuSections(AppRole? role) {
  if (role == null) return const [];
  final areas = {
    'Sales': salesMenu(role),
    'Pipeline': [...pipelineMenu(role), ...crmWebMenu(role)],
    'Catalog': [...catalogMenu(role), ...commerceWebMenu(role)],
    'Insights': insightsWebMenu(role),
    'Outreach': outreachWebMenu(role),
    'Inbox': inboxMenu(role),
    'Manage': adminMenu(role),
    'Settings': settingsWebMenu(role),
    'About': publicWebMenu(role),
  };
  return [
    for (final area in areas.entries)
      if (area.value.where((item) => canAccess(item.path, role)).toList()
          case final items when items.isNotEmpty)
        (title: area.key, items: items),
  ];
}
