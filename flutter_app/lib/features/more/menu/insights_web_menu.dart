import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> insightsWebMenu(AppRole role) => const [
  AppMenuItem('/saved-reports', 'Saved reports', Icons.bar_chart_outlined),
  AppMenuItem('/md-custom-report', 'Company report', Icons.summarize_outlined),
];
