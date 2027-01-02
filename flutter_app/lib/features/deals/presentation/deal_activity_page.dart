import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

const _kinds = {
  'email': ('Email', Icons.mail_outline),
  'call': ('Call', Icons.call_outlined),
  'meeting': ('Meeting', Icons.event_outlined),
  'task': ('Task', Icons.check_circle_outline),
  'note': ('Note', Icons.note_outlined),
  'follow_up': ('Follow-up', Icons.event_repeat_outlined),
  'whatsapp': ('WhatsApp', Icons.chat_outlined),
  'audit': ('Update', Icons.history),
};

class ActivityTile extends StatelessWidget {
  const ActivityTile(this.item, {super.key});

  final ActivityItem item;

  @override
  Widget build(BuildContext context) {
    final kind = _kinds[item.kind];
    final meta = [
      context.t(kind?.$1 ?? item.kind),
      formatDateTime(item.occurredAt),
    ].join(' · ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(kind?.$2 ?? Icons.history),
      title: Text(item.title),
      subtitle: Text([?item.body, meta].join('\n')),
    );
  }
}

/// Every timeline entry of a deal, newest first.
class DealActivityPage extends ConsumerStatefulWidget {
  const DealActivityPage({super.key, required this.dealId});

  final int dealId;

  @override
  ConsumerState<DealActivityPage> createState() => _DealActivityPageState();
}

class _DealActivityPageState extends ConsumerState<DealActivityPage> {
  late final _list = PagedListController<ActivityItem>(
    (skip, limit) => ref
        .read(dealRepositoryProvider)
        .activity(widget.dealId, skip: skip, limit: limit),
  );

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('Activity'))),
    body: PagedListView<ActivityItem>(
      controller: _list,
      emptyTitle: 'No activity yet.',
      itemBuilder: (context, item) => ActivityTile(item),
    ),
  );
}
