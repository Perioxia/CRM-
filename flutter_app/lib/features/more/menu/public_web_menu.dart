import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/features/more/menu/menu_item.dart';

List<AppMenuItem> publicWebMenu(AppRole role) => const [
  AppMenuItem('/about', 'About', Icons.info_outline),
  AppMenuItem('/privacy', 'Privacy Policy', Icons.privacy_tip_outlined),
];
