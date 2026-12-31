import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';

IconData _icon(String kind) => switch (kind) {
  'email' => Icons.mail_outline,
  'call' => Icons.call_outlined,
  'meeting' => Icons.event_outlined,
  'task' => Icons.check_circle_outline,
  _ => Icons.history,
};

class ActivityTile extends StatelessWidget {
  const ActivityTile(this.item, {super.key});

  final ActivityItem item;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(_icon(item.kind)),
    title: Text(item.title),
    subtitle: Text([?item.body, formatDateTime(item.occurredAt)].join('\n')),
  );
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
