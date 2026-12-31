import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/settings_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';

final require2faProvider = FutureProvider.autoDispose<bool>(
  (ref) => ref.watch(settingsRepositoryProvider).require2fa(),
);

final customFieldsProvider = FutureProvider.autoDispose<List<FieldDef>>(
  (ref) => ref.watch(settingsRepositoryProvider).customFields(),
);

final retentionDaysProvider = FutureProvider.autoDispose<int>(
  (ref) => ref.watch(settingsRepositoryProvider).retentionDays(),
);

final apiKeysProvider = FutureProvider.autoDispose<List<ApiKeyInfo>>(
  (ref) => ref.watch(settingsRepositoryProvider).apiKeys(),
);

final webhooksProvider = FutureProvider.autoDispose<List<WebhookEndpoint>>(
  (ref) => ref.watch(settingsRepositoryProvider).webhooks(),
);

final samlProvider = FutureProvider.autoDispose<SamlConfig>(
  (ref) => ref.watch(settingsRepositoryProvider).saml(),
);

final accountingProvider = FutureProvider.autoDispose<AccountingState>(
  (ref) => ref.watch(settingsRepositoryProvider).accounting(),
);

final einvoiceProvider = FutureProvider.autoDispose<EinvoiceConnection>(
  (ref) => ref.watch(settingsRepositoryProvider).einvoice(),
);

typedef TerritorySetup = ({
  List<Territory> territories,
  List<TeamOption> teams,
});

final territoriesProvider = FutureProvider.autoDispose<TerritorySetup>((
  ref,
) async {
  final repo = ref.watch(settingsRepositoryProvider);
  final md = ref.watch(authProvider.select((auth) => auth.user?.role == 'md'));
  return (
    territories: await repo.territories(),
    teams: await repo.teams(md: md),
  );
});

final sandboxProvider = FutureProvider.autoDispose<SandboxStatus>(
  (ref) => ref.watch(settingsRepositoryProvider).sandbox(),
);

final scoringRulesProvider = FutureProvider.autoDispose
    .family<List<ScoringRule>, String>(
      (ref, entity) =>
          ref.watch(settingsRepositoryProvider).scoringRules(entity),
    );

final predictionsProvider = FutureProvider.autoDispose<Predictions>(
  (ref) => ref.watch(settingsRepositoryProvider).predictions(),
);

final marketplaceProvider = FutureProvider.autoDispose<List<MarketplaceApp>>(
  (ref) => ref.watch(settingsRepositoryProvider).marketplace(),
);
