import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/whatsapp_thread.dart';
import 'package:perioxia_crm/data/repositories/whatsapp_repository.dart';
import 'package:perioxia_crm/features/conversations/providers/conversations_provider.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

class ConversationsScreen extends ConsumerStatefulWidget {
  const ConversationsScreen({super.key});

  @override
  ConsumerState<ConversationsScreen> createState() =>
      _ConversationsScreenState();
}

class _ConversationsScreenState extends ConsumerState<ConversationsScreen> {
  late final _list = PagedListController<WhatsAppThread>(
    (skip, limit) => ref
        .read(whatsAppRepositoryProvider)
        .threads(
          unanswered: ref.read(unansweredOnlyProvider),
          skip: skip,
          limit: limit,
        ),
  );

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  Future<void> _open(WhatsAppThread thread) async {
    if (thread.leadId == null && thread.clientId == null) {
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(thread.title),
          scrollable: true,
          content: Text(
            [
              ?thread.lastBody,
              context.t('There is no lead to reply on.'),
            ].join('\n\n'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: Text(context.t('Close')),
            ),
          ],
        ),
      );
      return;
    }
    final phone = thread.phone ?? '';
    await context.push(
      Uri(
        path: '/conversations/thread',
        queryParameters: {
          'name': thread.title,
          if (thread.leadId != null)
            'leadId': '${thread.leadId}'
          else
            'clientId': '${thread.clientId}',
          if (phone.isNotEmpty) 'phone': phone,
        },
      ).toString(),
    );
    if (mounted) _list.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final unanswered = ref.watch(unansweredOnlyProvider);
    ref.listen(unansweredOnlyProvider, (_, _) => _list.reload());
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Conversations'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (only, label) in const [
                  (true, 'Unanswered'),
                  (false, 'All'),
                ])
                  ChoiceChip(
                    label: Text(context.t(label)),
                    selected: unanswered == only,
                    onSelected: (_) =>
                        ref.read(unansweredOnlyProvider.notifier).select(only),
                  ),
              ],
            ),
          ),
          Expanded(
            child: PagedListView<WhatsAppThread>(
              controller: _list,
              emptyTitle: 'No conversations yet',
              emptySubtitle: 'WhatsApp threads for your leads show up here',
              emptyIcon: Icons.chat_bubble_outline,
              itemBuilder: _tile,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tile(BuildContext context, WhatsAppThread thread) {
    final body = thread.lastBody?.trim() ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          context.t(thread.title),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              body.isNotEmpty
                  ? body
                  : context.t(
                      thread.lastMediaType == null ? '—' : 'Attachment',
                    ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Wrap(
              spacing: 8,
              children: [
                Text(
                  formatDateTime(thread.lastAt),
                  style: TextStyle(fontSize: 11, color: context.desk.textMuted),
                ),
                if (thread.unanswered)
                  Text(
                    context.t('Unanswered'),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: context.desk.warning,
                    ),
                  ),
              ],
            ),
          ],
        ),
        trailing: thread.unread > 0
            ? Badge(label: Text('${thread.unread}'))
            : null,
        onTap: () => _open(thread),
      ),
    );
  }
}
