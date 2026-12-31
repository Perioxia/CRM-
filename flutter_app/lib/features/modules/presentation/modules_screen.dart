import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/modules/providers/module_providers.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';

class ModulesScreen extends StatelessWidget {
  const ModulesScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<List<CustomModule>>(
    title: 'Custom modules',
    provider: customModulesProvider,
    children: (context, modules) => [
      if (modules.isEmpty)
        Muted(
          context.t(
            'No custom modules yet. Admins can create them in Settings.',
          ),
        ),
      for (final module in modules)
        AdminCard(
          onTap: () => context.push('/modules/${module.slug}'),
          child: Text(
            module.name,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
    ],
  );
}
