import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';

/// Bumped after a write that can move a lead between lists, so open lists load
/// again.
final leadsRevisionProvider = NotifierProvider<LeadsRevision, int>(
  LeadsRevision.new,
);

class LeadsRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final leadDetailProvider = FutureProvider.autoDispose.family<LeadDetail, int>(
  (ref, id) => ref.watch(leadRepositoryProvider).getLead(id),
);

final leadDuplicatesProvider = FutureProvider.autoDispose
    .family<List<DuplicateLead>, int>(
      (ref, id) => ref.watch(leadRepositoryProvider).getDuplicates(id),
    );

final leadScoreProvider = FutureProvider.autoDispose.family<LeadScore, int>(
  (ref, id) => ref.watch(leadRepositoryProvider).getScore(id),
);

final leadTrashProvider = FutureProvider.autoDispose<List<TrashedLead>>(
  (ref) => ref.watch(leadRepositoryProvider).getTrash(),
);

/// Sales executives a manager or md may hand a lead to.
final teammatesProvider = FutureProvider.autoDispose
    .family<List<Teammate>, int?>(
      (ref, teamId) =>
          ref.watch(leadRepositoryProvider).getTeamMembers(teamId: teamId),
    );
