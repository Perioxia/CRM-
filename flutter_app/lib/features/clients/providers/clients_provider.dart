import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/client.dart';
import 'package:perioxia_crm/data/repositories/client_repository.dart';

final clientDetailProvider = FutureProvider.autoDispose
    .family<ClientDetail, int>(
      (ref, id) => ref.watch(clientRepositoryProvider).getClient(id),
    );

final clientChurnProvider = FutureProvider.autoDispose.family<Churn, int>(
  (ref, id) => ref.watch(clientRepositoryProvider).getChurn(id),
);

final accountOptionsProvider = FutureProvider.autoDispose<List<AccountOption>>(
  (ref) => ref.watch(clientRepositoryProvider).getAccounts(),
);
