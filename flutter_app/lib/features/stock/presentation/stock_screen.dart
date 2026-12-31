import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/stock/presentation/stock_dialogs.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class StockScreen extends ConsumerStatefulWidget {
  const StockScreen({super.key});

  @override
  ConsumerState<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends ConsumerState<StockScreen> {
  String _search = '';
  bool _lowOnly = false;

  /// Items with a write running. Held here because a card that scrolls away
  /// loses its own state.
  final _busy = <int>{};

  late final _controller = PagedListController<StockItem>(
    (skip, limit) => ref
        .read(catalogRepositoryProvider)
        .stock(
          skip: skip,
          limit: limit,
          search: _search,
          lowStockOnly: _lowOnly,
        ),
  );

  late final Timer _poll;

  @override
  void initState() {
    super.initState();
    // As on the web, quantities follow the server while the list is open.
    _poll = Timer.periodic(const Duration(seconds: 30), (_) {
      final visible = ModalRoute.of(context)?.isCurrent ?? true;
      final lifecycle = WidgetsBinding.instance.lifecycleState;
      if (visible &&
          (lifecycle == null || lifecycle == AppLifecycleState.resumed)) {
        _controller.poll();
      }
    });
  }

  @override
  void dispose() {
    _poll.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _write(
    StockItem item,
    Future<void> Function(CatalogRepository repository) write,
    String success,
  ) async {
    setState(() => _busy.add(item.id));
    await runWrite(
      context,
      () => write(ref.read(catalogRepositoryProvider)),
      success: success,
    );
    if (!mounted) return;
    // Reloads even after a failure: the server may have acted anyway.
    await _controller.refresh();
    if (mounted) setState(() => _busy.remove(item.id));
  }

  Future<void> _adjust(StockItem item, {required bool add}) async {
    final entry = await showDialog<StockAdjustment>(
      context: context,
      builder: (_) => AdjustDialog(item: item, add: add),
    );
    if (entry == null || !mounted) return;
    final args = {
      'count': entry.quantity,
      'unit': item.unit ?? '',
      'name': item.name,
      'current': item.quantity,
    };
    final confirmed = await confirmAction(
      context,
      title: add ? 'Add stock?' : 'Remove stock?',
      message: add
          ? context.t(
              'Add {count} {unit} to {name}. In stock now: {current}.',
              args,
            )
          : context.t(
              'Remove {count} {unit} from {name}. In stock now: {current}.',
              args,
            ),
      action: add ? 'Add stock' : 'Remove stock',
    );
    if (!confirmed || !mounted) return;
    await _write(
      item,
      (repository) => repository.adjustStock(
        item.id,
        add ? entry.quantity : -entry.quantity,
        note: entry.note,
      ),
      'Stock updated',
    );
  }

  Future<void> _delete(StockItem item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete stock item?',
      message: context.t(
        'Permanently delete {name} ({count} {unit} in stock). This cannot be '
        'undone.',
        {'name': item.name, 'count': item.quantity, 'unit': item.unit ?? ''},
      ),
      action: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _write(
      item,
      (repository) => repository.deleteStockItem(item.id),
      'Stock item deleted',
    );
  }

  Future<void> _create() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const StockItemForm(),
      ),
    );
    if (mounted) await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    // As on the web, only the purchase team changes stock here.
    final canManage =
        appRoleOf(ref.watch(authProvider).user) == AppRole.purchase;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('Stock'))),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(context.t('Add item')),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              hint: 'Search by name, SKU, or category',
              onChanged: (value) {
                _search = value;
                _controller.reload();
              },
            ),
          ),
          FilterChips<bool>(
            options: const [(false, 'All'), (true, 'Low stock')],
            selected: _lowOnly,
            onSelected: (value) {
              setState(() => _lowOnly = value);
              _controller.reload();
            },
          ),
          ItemCount(_controller),
          Expanded(
            child: PagedListView<StockItem>(
              controller: _controller,
              emptyTitle: 'No stock items',
              emptyIcon: Icons.inventory_2_outlined,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemBuilder: (context, item) => _card(item, canManage),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(StockItem item, bool canManage) {
    final busy = _busy.contains(item.id);
    return SectionCard(
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            Text(
              item.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            StatusBadge(
              label: item.isLowStock ? 'Low stock' : 'In stock',
              color: item.isLowStock
                  ? context.desk.warning
                  : context.desk.success,
            ),
          ],
        ),
        Text(
          [?item.sku, ?item.category, formatInr(item.unitPrice)].join(' · '),
          style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
        ),
        InfoRow('Available', '${item.quantity} ${item.unit ?? ''}'),
        InfoRow('Reorder level', '${item.reorderLevel}'),
        if (canManage) ...[
          if (busy) const LinearProgressIndicator(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: busy ? null : () => _adjust(item, add: true),
                icon: const Icon(Icons.add, size: 18),
                label: Text(context.t('Add stock')),
              ),
              OutlinedButton.icon(
                onPressed: busy ? null : () => _adjust(item, add: false),
                icon: const Icon(Icons.remove, size: 18),
                label: Text(context.t('Remove stock')),
              ),
              IconButton(
                tooltip: context.t('Delete'),
                icon: Icon(Icons.delete_outline, color: context.desk.error),
                onPressed: busy ? null : () => _delete(item),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
