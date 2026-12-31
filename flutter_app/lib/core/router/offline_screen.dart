import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/shared/widgets/empty_state.dart';
import 'package:perioxia_crm/shared/widgets/loading_indicator.dart';
import 'package:perioxia_crm/shared/widgets/scrollable_fill.dart';

/// Shown when the session could not be checked. The tokens are kept.
class OfflineScreen extends ConsumerWidget {
  const OfflineScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final retrying = auth.status == AuthStatus.loading;
    return Scaffold(
      body: SafeArea(
        child: ScrollableFill(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              EmptyState(
                icon: Icons.cloud_off_outlined,
                title: context.t('Cannot reach the server'),
                subtitle: context.t(
                  auth.error ?? 'Check your internet and try again.',
                ),
              ),
              if (retrying)
                const AppLoadingIndicator()
              else
                FilledButton(
                  onPressed: () => ref.read(authProvider.notifier).retry(),
                  child: Text(context.t('Retry')),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
