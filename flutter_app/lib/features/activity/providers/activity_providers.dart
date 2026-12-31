import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/activity.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';

/// Bumped after a write that adds to a record's history.
final activityRevisionProvider = NotifierProvider<ActivityRevision, int>(
  ActivityRevision.new,
);

class ActivityRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

final emailsProvider = FutureProvider.autoDispose
    .family<List<EmailEntry>, ActivityParent>((ref, parent) {
      ref.watch(activityRevisionProvider);
      return ref.watch(activityRepositoryProvider).emails(parent);
    });

final whatsAppProvider = FutureProvider.autoDispose
    .family<({List<WhatsAppEntry> items, bool sessionOpen}), ActivityParent>((
      ref,
      parent,
    ) {
      ref.watch(activityRevisionProvider);
      return ref.watch(activityRepositoryProvider).whatsApp(parent);
    });
