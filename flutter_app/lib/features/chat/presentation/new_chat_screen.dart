import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/chat.dart';
import 'package:perioxia_crm/data/repositories/chat_repository.dart';
import 'package:perioxia_crm/features/chat/chat_providers.dart';
import 'package:perioxia_crm/features/chat/presentation/chat_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// The most the directory returns; searching by name reaches everyone else.
const _directoryLimit = 50;

final chatDirectoryProvider = FutureProvider.autoDispose
    .family<List<ChatPerson>, String>(
      (ref, query) => ref
          .watch(chatRepositoryProvider)
          .directory(query, limit: _directoryLimit),
    );

class NewChatScreen extends ConsumerStatefulWidget {
  const NewChatScreen({super.key});

  @override
  ConsumerState<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends ConsumerState<NewChatScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final people = chatDirectoryProvider(_query);
    final service = ref.watch(chatServiceProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('New chat'))),
      body: ChatGate(
        service: service,
        builder: (context) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: SearchField(
                hint: 'Search people',
                onChanged: (query) => setState(() => _query = query),
              ),
            ),
            Expanded(
              child: AsyncView<List<ChatPerson>>(
                value: ref.watch(people),
                onRetry: () => ref.invalidate(people),
                isEmpty: (list) => list.isEmpty,
                emptyTitle: 'No people found',
                emptyIcon: Icons.person_search_outlined,
                data: _list,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _list(List<ChatPerson> people) {
    final capped = people.length >= _directoryLimit;
    return WriteBuilder(
      builder: (context, run) => ListView.builder(
        itemCount: people.length + (capped ? 1 : 0),
        itemBuilder: (context, index) {
          if (index == people.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                context.t('Search by name to find more people.'),
                textAlign: TextAlign.center,
                style: TextStyle(color: context.desk.textMuted),
              ),
            );
          }
          final person = people[index];
          return ListTile(
            enabled: run != null,
            leading: ChatAvatar(name: person.fullName),
            title: Text(person.fullName),
            subtitle: Text(chatPersonSubtitle(context, person)),
            onTap: run == null ? null : () => run(() => _start(person)),
          );
        },
      ),
    );
  }

  Future<void> _start(ChatPerson person) async {
    final service = ref.read(chatServiceProvider);
    final chat = await ref.read(chatRepositoryProvider).startDirect(person.id);
    service.requestReconcile();
    if (mounted) context.pushReplacement('/chat/${chat.id}');
  }
}
