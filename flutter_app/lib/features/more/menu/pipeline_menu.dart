import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> pipelineMenu(AppRole role) => [
  const AppMenuItem('/deals', 'Deals', Icons.track_changes_outlined),
  const AppMenuItem('/accounts', 'Accounts', Icons.apartment_outlined),
  // Managers and the MD open quotes from a deal, as on the web.
  if (role == AppRole.sales)
    const AppMenuItem('/quotes', 'Quotations', Icons.request_quote_outlined),
  const AppMenuItem('/forecast', 'Forecast', Icons.trending_up),
];
