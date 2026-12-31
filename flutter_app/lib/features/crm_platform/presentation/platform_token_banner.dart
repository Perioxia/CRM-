import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_exchange_dialog.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';

/// The body of a platform screen: [child] under the banner that asks for the
/// password when the platform token is missing.
class PlatformBody extends StatelessWidget {
  const PlatformBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PlatformTokenMissingBanner(),
      Expanded(child: child),
    ],
  );
}

/// Shown when the platform JWT is missing (e.g. OTP sign-in).
class PlatformTokenMissingBanner extends ConsumerWidget {
  const PlatformTokenMissingBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref
        .watch(platformTokenPresentProvider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (_, _) => MaterialBanner(
            content: Text(context.t('Could not read your saved sign-in.')),
            actions: [
              TextButton(
                onPressed: () => ref.invalidate(platformTokenPresentProvider),
                child: Text(context.t('Retry')),
              ),
            ],
          ),
          data: (hasToken) {
            if (hasToken) return const SizedBox.shrink();
            return MaterialBanner(
              content: Text(
                context.t(
                  'Platform access is off. Enter your password to continue.',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => showPlatformTokenExchangeDialog(context),
                  child: Text(context.t('Enter password')),
                ),
                TextButton(
                  onPressed: () => context.go('/login'),
                  child: Text(context.t('Sign in')),
                ),
              ],
            );
          },
        );
  }
}
