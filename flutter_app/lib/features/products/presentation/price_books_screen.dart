import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/commerce_settings_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

final priceBooksProvider = FutureProvider.autoDispose<List<PriceBookSummary>>(
  (ref) => ref.watch(commerceSettingsRepositoryProvider).priceBooks(),
);

/// Named price lists per product (`/settings/price-books`).
class PriceBooksScreen extends ConsumerStatefulWidget {
  const PriceBooksScreen({super.key});

  @override
  ConsumerState<PriceBooksScreen> createState() => _PriceBooksScreenState();
}

class _PriceBooksScreenState extends ConsumerState<PriceBooksScreen> {
  bool _busy = false;

  Future<void> _write(Future<void> Function() write, String success) async {
    setState(() => _busy = true);
    await runWrite(context, write, success: success);
    if (!mounted) return;
    ref.invalidate(priceBooksProvider);
    setState(() => _busy = false);
  }

  Future<void> _create(List<PriceBookSummary> books) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _NewBookDialog(),
    );
    if (name == null || !mounted) return;
    final repository = ref.read(commerceSettingsRepositoryProvider);
    await _write(
      () => repository.createPriceBook(name, isDefault: books.isEmpty),
      'Price book added',
    );
  }

  Future<void> _setDefault(PriceBookSummary book) async {
    final confirmed = await confirmAction(
      context,
      title: 'Set default?',
      message: context.t(
        '{name} will price new quotes and invoices when no book is chosen.',
        {'name': book.name},
      ),
      action: 'Set default',
    );
    if (!confirmed || !mounted) return;
    final repository = ref.read(commerceSettingsRepositoryProvider);
    await _write(
      () => repository.setDefaultPriceBook(book.id),
      'Default price book set',
    );
  }

  Future<void> _delete(PriceBookSummary book) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this price book?',
      message: context.t('{name} and its {count} prices are removed.', {
        'name': book.name,
        'count': book.entryCount,
      }),
      action: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    final repository = ref.read(commerceSettingsRepositoryProvider);
    await _write(
      () => repository.deletePriceBook(book.id),
      'Price book deleted',
    );
  }

  Future<void> _open(int id) async {
    await context.push('/price-books/$id');
    if (mounted) ref.invalidate(priceBooksProvider);
  }

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(priceBooksProvider);
    final busy = _busy || books.isLoading;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Price books'))),
      floatingActionButton: books.whenOrNull(
        data: (list) => FloatingActionButton.extended(
          onPressed: busy ? null : () => _create(list),
          icon: const Icon(Icons.add),
          label: Text(context.t('Add book')),
        ),
      ),
      body: AsyncView<List<PriceBookSummary>>(
        value: books,
        onRetry: () => ref.invalidate(priceBooksProvider),
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No books yet.',
        emptyIcon: Icons.sell_outlined,
        data: (list) => RefreshIndicator(
          onRefresh: () =>
              settleRefresh(ref.refresh(priceBooksProvider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  context.t(
                    'Named price lists per product. The default book applies to new quotes and invoices when no book is chosen.',
                  ),
                  style: TextStyle(color: context.desk.textSecondary),
                ),
              ),
              for (final book in list) _card(book, busy),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(PriceBookSummary book, bool busy) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(book.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    book.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (book.isDefault)
                    StatusBadge(label: 'default', color: context.desk.success),
                  if (!book.isActive)
                    StatusBadge(
                      label: 'Inactive',
                      color: context.desk.textMuted,
                    ),
                ],
              ),
              Text(
                context.t('{count} prices', {'count': book.entryCount}),
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  if (!book.isDefault)
                    TextButton(
                      onPressed: busy ? null : () => _setDefault(book),
                      child: Text(context.t('Set default')),
                    ),
                  TextButton.icon(
                    onPressed: busy ? null : () => _delete(book),
                    style: TextButton.styleFrom(
                      foregroundColor: context.desk.error,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: Text(context.t('Delete')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NewBookDialog extends StatefulWidget {
  const _NewBookDialog();

  @override
  State<_NewBookDialog> createState() => _NewBookDialogState();
}

class _NewBookDialogState extends State<_NewBookDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('Add book')),
    content: TextField(
      controller: _name,
      autofocus: true,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(labelText: context.t('New book name')),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      FilledButton(
        onPressed: _name.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _name.text.trim()),
        child: Text(context.t('Add')),
      ),
    ],
  );
}
