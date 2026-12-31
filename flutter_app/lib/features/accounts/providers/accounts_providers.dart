import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/account.dart';
import 'package:perioxia_crm/data/repositories/account_repository.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';

final accountListProvider = FutureProvider.autoDispose
    .family<List<Account>, String>((ref, search) {
      ref.refreshOnPipelineWrite();
      return ref.watch(accountRepositoryProvider).list(search: search);
    });

final accountProvider = FutureProvider.autoDispose.family<Account, int>((
  ref,
  id,
) {
  ref.refreshOnPipelineWrite();
  return ref.watch(accountRepositoryProvider).get(id);
});
