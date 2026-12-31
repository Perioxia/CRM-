import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/follow_up.dart';
import 'package:perioxia_crm/data/repositories/follow_up_repository.dart';

enum FollowUpFilter { all, today, overdue }

final followUpFilterProvider =
    NotifierProvider<FollowUpFilterSelection, FollowUpFilter>(
      FollowUpFilterSelection.new,
    );

class FollowUpFilterSelection extends Notifier<FollowUpFilter> {
  @override
  FollowUpFilter build() => FollowUpFilter.all;

  void select(FollowUpFilter filter) => state = filter;
}

final followUpsProvider = FutureProvider.autoDispose<List<FollowUp>>(
  (ref) => ref.watch(followUpRepositoryProvider).getAll(),
);
