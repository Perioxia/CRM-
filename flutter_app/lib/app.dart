import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/i18n/locale_provider.dart';
import 'package:perioxia_crm/core/router/app_router.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/core/theme/theme_mode_provider.dart';
import 'package:perioxia_crm/features/calls/call_overlay.dart';
import 'package:perioxia_crm/features/softphone/softphone_host.dart';

class PerioxiaCRM extends ConsumerWidget {
  const PerioxiaCRM({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Perioxia CRM',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: ref.watch(themeModeProvider),
      locale: ref.watch(localeProvider),
      supportedLocales: supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: ref.watch(appRouterProvider),
      builder: (_, child) => CallHost(child: SoftphoneHost(child: child!)),
    );
  }
}
