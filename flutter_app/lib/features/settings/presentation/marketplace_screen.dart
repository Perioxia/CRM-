import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/features/settings/providers/settings_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class MarketplaceScreen extends StatelessWidget {
  const MarketplaceScreen({super.key});

  @override
  Widget build(BuildContext context) => LoadedScreen<List<MarketplaceApp>>(
    title: 'Marketplace',
    provider: marketplaceProvider,
    children: (context, apps) => [
      Text(
        context.t(
          'First-party apps only. Installing bookmarks a feature we already ship — there is no third-party store.',
        ),
      ),
      const SizedBox(height: 12),
      if (apps.isEmpty) Muted(context.t('No apps in the catalog.')),
      for (final app in apps) _App(key: ValueKey(app.slug), app: app),
    ],
  );
}

class _App extends ConsumerWidget {
  const _App({super.key, required this.app});

  final MarketplaceApp app;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final installed = app.status == 'installed';
    return AdminCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t(app.name),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          Muted(context.t(app.summary)),
          Muted(
            context.t(switch (app.status) {
              'installed' => 'Installed',
              'uninstalled' => 'Uninstalled',
              _ => 'Not installed',
            }),
          ),
          WriteBuilder(
            builder: (context, run) => Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => context.push(app.settingsHref),
                  child: Text(context.t('Open settings')),
                ),
                if (installed)
                  OutlinedButton(
                    onPressed: run == null
                        ? null
                        : () async {
                            final ok = await confirmAction(
                              context,
                              title: context.t('Uninstall?'),
                              message: context.t(
                                '{name} is removed from your installed apps.',
                                {'name': context.t(app.name)},
                              ),
                              confirm: context.t('Uninstall'),
                              destructive: true,
                            );
                            if (!ok || !context.mounted) return;
                            await run(
                              () => ref
                                  .read(settingsRepositoryProvider)
                                  .uninstallApp(app.slug),
                              success: 'Uninstalled',
                              onSuccess: () =>
                                  ref.invalidate(marketplaceProvider),
                            );
                          },
                    child: Text(context.t('Uninstall')),
                  )
                else
                  FilledButton(
                    onPressed: run == null
                        ? null
                        : () => run(
                            () => ref
                                .read(settingsRepositoryProvider)
                                .installApp(app.slug),
                            success: 'Installed',
                            onSuccess: () =>
                                ref.invalidate(marketplaceProvider),
                          ),
                    child: Text(context.t('Install')),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
