import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/features/modules/providers/module_providers.dart';

/// The company's modules in the More menu, like the web sidebar. Nothing shows
/// when there are none.
class CustomModulesSection extends ConsumerWidget {
  const CustomModulesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(customModulesProvider)
      .when(
        loading: () => const SizedBox.shrink(),
        error: (_, _) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: const Icon(Icons.layers_outlined, size: 22),
          title: Text(
            context.t('Could not load custom modules. Tap to retry.'),
          ),
          onTap: () => ref.invalidate(customModulesProvider),
        ),
        data: (modules) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (modules.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 20, 4, 4),
                child: Text(
                  context.t('Custom modules'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.desk.textMuted,
                  ),
                ),
              ),
            for (final module in modules)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.layers_outlined, size: 22),
                title: Text(module.name),
                trailing: Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: context.desk.textMuted,
                ),
                onTap: () => context.push('/modules/${module.slug}'),
              ),
          ],
        ),
      );
}
