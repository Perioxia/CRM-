import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/admin_platform.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/crm_platform/presentation/platform_token_banner.dart';
import 'package:perioxia_crm/features/crm_platform/providers/crm_platform_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';

/// Operator identity as validated by `GET /api/platform/auth/me` (platform JWT).
class CrmPlatformSessionScreen extends ConsumerWidget {
  const CrmPlatformSessionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Platform session'))),
      body: PlatformBody(
        child: AsyncView<PlatformOperator>(
          value: ref.watch(crmPlatformAuthMeProvider),
          onRetry: () => ref.invalidate(crmPlatformAuthMeProvider),
          data: (operator) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                operator.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Muted(operator.email),
              const SizedBox(height: 16),
              InfoRow(context.t('User ID'), '${operator.id}'),
              InfoRow(context.t('Role'), operator.role.toUpperCase()),
              const SizedBox(height: 16),
              Muted(
                context.t(
                  'This is the account the platform API recognises. It should match the account you signed in with.',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
