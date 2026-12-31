import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:perioxia_crm/data/models/whatsapp_thread.dart';
import 'package:perioxia_crm/data/repositories/whatsapp_repository.dart';

final unansweredOnlyProvider = NotifierProvider<UnansweredOnly, bool>(
  UnansweredOnly.new,
);

class UnansweredOnly extends Notifier<bool> {
  @override
  bool build() => true;

  void select(bool only) => state = only;
}

/// The lead or client a thread belongs to.
typedef ThreadQuery = ({int? leadId, int? clientId});

final threadMessagesProvider = FutureProvider.autoDispose
    .family<WhatsAppThreadMessages, ThreadQuery>(
      (ref, query) => ref
          .watch(whatsAppRepositoryProvider)
          .messages(leadId: query.leadId, clientId: query.clientId),
    );

final whatsAppTemplatesProvider =
    FutureProvider.autoDispose<List<WhatsAppTemplate>>(
      (ref) => ref.watch(whatsAppRepositoryProvider).templates(),
    );
