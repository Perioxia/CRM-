import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/invoice_repository.dart';
import 'package:perioxia_crm/data/repositories/purchase_repository.dart';
import 'package:perioxia_crm/features/invoices/order_totals.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/picker_screen.dart';
import 'package:perioxia_crm/features/products/products_common.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef _Pricing = ({
  List<PriceBook> books,
  int? bookId,
  Map<int, num> prices,
  num taxRate,
});

final _pricingProvider = FutureProvider.autoDispose<_Pricing>((ref) async {
  final repository = ref.watch(catalogRepositoryProvider);
  final taxRate = await ref.watch(invoiceRepositoryProvider).orderTaxRate();
  final books = await repository.priceBooks();
  final book = books.where((b) => b.isDefault).firstOrNull ?? books.firstOrNull;
  return (
    books: books,
    bookId: book?.id,
    prices: book == null
        ? const <int, num>{}
        : await repository.bookPrices(book.id),
    taxRate: taxRate,
  );
});

num? _parseAmount(String text) => num.tryParse(text.trim().replaceAll(',', ''));

class _Line {
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final unitPrice = TextEditingController();
  final hsn = TextEditingController();
  Product? product;
  StockItem? stock;

  void dispose() {
    description.dispose();
    quantity.dispose();
    unitPrice.dispose();
    hsn.dispose();
  }
}

/// New sales order (`POST /api/invoices`) or, with [purchase], new draft invoice
/// from the purchase desk. Pops the new record's id. Totals and GST are left to
/// the server.
class InvoiceFormScreen extends ConsumerStatefulWidget {
  const InvoiceFormScreen({super.key, this.purchase = false, this.client});

  final bool purchase;

  /// Chosen already, when the form is opened from that client.
  final ClientOption? client;

  static Future<int?> open(
    BuildContext context, {
    bool purchase = false,
    ClientOption? client,
  }) => Navigator.of(context).push<int>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => InvoiceFormScreen(purchase: purchase, client: client),
    ),
  );

  @override
  ConsumerState<InvoiceFormScreen> createState() => _InvoiceFormScreenState();
}

class _InvoiceFormScreenState extends ConsumerState<InvoiceFormScreen> {
  final _form = GlobalKey<FormState>();
  final _lines = [_Line()];
  final _tax = TextEditingController();
  final _discount = TextEditingController();
  final _dueDays = TextEditingController(text: '30');
  final _notes = TextEditingController();
  late ClientOption? _client = widget.client;
  ({int? id, Map<int, num> prices})? _book;

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _tax.dispose();
    _discount.dispose();
    _dueDays.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// What was picked belongs to the previous user or team.
  void _reset() => setState(() {
    for (final line in _lines) {
      line.dispose();
    }
    _lines
      ..clear()
      ..add(_Line());
    _client = null;
    _book = null;
  });

  Future<void> _pickClient() async {
    final picked = await pickFrom<ClientOption>(
      context,
      title: 'Choose client',
      fetch: (search, skip, limit) => ref
          .read(catalogRepositoryProvider)
          .clients(search: search, skip: skip, limit: limit),
      label: (c) => c.name,
      detail: (c) => c.company ?? '',
    );
    if (picked != null && mounted) setState(() => _client = picked);
  }

  Future<void> _pickProduct(_Line line, _Pricing pricing) async {
    final picked = await pickFrom<Product>(
      context,
      title: 'Choose product',
      fetch: (search, skip, limit) => ref
          .read(catalogRepositoryProvider)
          .products(search: search, skip: skip, limit: limit, activeOnly: true),
      label: (p) => p.name,
      detail: (p) => [
        formatInr(p.unitPrice),
        context.t(kindLabels[p.kind] ?? p.kind),
        'GST ${formatQuantity(p.taxRate)}%',
        ?p.sku,
      ].join(' · '),
    );
    if (picked == null || !mounted) return;
    final prices = _book?.prices ?? pricing.prices;
    setState(() {
      line
        ..product = picked
        ..stock = null;
      line.description.text = picked.name;
      line.unitPrice.text = formatQuantity(
        prices[picked.id] ?? picked.unitPrice,
      );
      line.hsn.text = picked.hsn ?? '';
    });
  }

  Future<void> _pickStock(_Line line) async {
    final picked = await pickFrom<StockItem>(
      context,
      title: 'Choose stock item',
      fetch: (search, skip, limit) => ref
          .read(catalogRepositoryProvider)
          .stock(search: search, skip: skip, limit: limit, inStockOnly: true),
      label: (s) => s.name,
      detail: (s) => [
        formatInr(s.unitPrice),
        '${s.quantity} ${s.unit ?? ''}',
        ?s.sku,
      ].join(' · '),
    );
    if (picked == null || !mounted) return;
    setState(() {
      line
        ..stock = picked
        ..product = null;
      line.description.text = picked.name;
      line.unitPrice.text = formatQuantity(picked.unitPrice);
      line.hsn.clear();
    });
  }

  Future<void> _selectBook(int? id) => runWrite(context, () async {
    final prices = id == null
        ? const <int, num>{}
        : await ref.read(catalogRepositoryProvider).bookPrices(id);
    if (!mounted) return;
    setState(() {
      _book = (id: id, prices: prices);
      for (final line in _lines) {
        final product = line.product;
        if (product != null) {
          line.unitPrice.text = formatQuantity(
            prices[product.id] ?? product.unitPrice,
          );
        }
      }
    });
  });

  Map<String, dynamic> _payload(int? bookId) {
    final tax = _parseAmount(_tax.text);
    return {
      'client_id': _client!.id,
      'price_book_id': ?bookId,
      'items': [
        for (final line in _lines)
          {
            'description': line.description.text.trim(),
            'quantity': int.parse(line.quantity.text.trim()),
            'unit_price': _parseAmount(line.unitPrice.text),
            'hsn': line.hsn.text.trim().isEmpty ? null : line.hsn.text.trim(),
            'product_id': line.product?.id,
            // Purchase invoices take nothing out of stock.
            if (!widget.purchase) 'stock_item_id': line.stock?.id,
          },
      ],
      // Left out, the server works GST out itself; 0 would mean no tax.
      'tax': ?tax,
      'discount': _parseAmount(_discount.text) ?? 0,
      'due_days': int.parse(_dueDays.text.trim()),
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
    };
  }

  /// The same stock item on several lines is counted together.
  String? _stockProblem() {
    for (final line in _lines) {
      final stock = line.stock;
      if (stock == null) continue;
      final requested = _lines
          .where((other) => other.stock?.id == stock.id)
          .fold(0, (sum, other) => sum + _quantity(other));
      if (requested > stock.quantity) {
        return context.t(
          'Insufficient stock for "{name}". Available: {available}, requested total: {requested}.',
          {
            'name': stock.name,
            'available': stock.quantity,
            'requested': requested,
          },
        );
      }
    }
    return null;
  }

  static int _quantity(_Line line) =>
      int.tryParse(line.quantity.text.trim()) ?? 0;

  Future<void> _submit(WriteRunner run, int? bookId) async {
    if (!_form.currentState!.validate()) return;
    final problem = _client == null
        ? context.t('Select a client')
        : _stockProblem();
    if (problem != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final args = {'client': _client!.name, 'count': _lines.length};
    final confirmed = await confirmAction(
      context,
      title: widget.purchase ? 'Create draft invoice?' : 'Create order?',
      message: widget.purchase
          ? context.t('Draft invoice for {client}, {count} line(s).', args)
          : context.t(
              'Order for {client}, {count} line(s). Stock-linked items are '
              'taken out of stock.',
              args,
            ),
      action: 'Create',
    );
    if (!confirmed) return;
    int? created;
    final body = _payload(bookId);
    await run(
      () async => created = widget.purchase
          ? await ref.read(purchaseRepositoryProvider).createInvoice(body)
          : await ref.read(invoiceRepositoryProvider).create(body),
      success: widget.purchase ? 'Draft invoice created' : 'Order created',
      onSuccess: () => Navigator.of(context).pop(created),
    );
  }

  String? _amountValidator(String? value, {bool required = false}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return required ? context.t('Required') : null;
    final amount = _parseAmount(text);
    return amount == null || amount < 0
        ? context.t('Enter a number, 0 or more')
        : null;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => _reset());
    final pricing = ref.watch(_pricingProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.t(widget.purchase ? 'New invoice' : 'Create Order'),
        ),
      ),
      body: AsyncView<_Pricing>(
        value: pricing,
        onRetry: () => ref.invalidate(_pricingProvider),
        data: _body,
      ),
    );
  }

  Widget _body(_Pricing pricing) {
    final bookId = _book == null ? pricing.bookId : _book!.id;
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: widget.client != null && _client != null
                  ? null
                  : _pickClient,
              icon: Icon(
                widget.client != null && _client != null
                    ? Icons.lock_outline
                    : Icons.person_search_outlined,
              ),
              label: Text(_client?.name ?? context.t('Choose client')),
            ),
            if (pricing.books.isNotEmpty) ...[
              const SizedBox(height: 12),
              // Controlled, so a book whose prices failed to load is not shown
              // as chosen.
              InputDecorator(
                decoration: InputDecoration(labelText: context.t('Price book')),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int?>(
                    value: bookId,
                    isExpanded: true,
                    isDense: true,
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(context.t('List price only')),
                      ),
                      for (final book in pricing.books)
                        DropdownMenuItem(
                          value: book.id,
                          child: Text(
                            book.isDefault
                                ? '${book.name} ${context.t('(default)')}'
                                : book.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: _selectBook,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            if (widget.purchase)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  context.t(
                    'Purchase invoices do not take items out of stock.',
                  ),
                ),
              ),
            for (final line in _lines) _lineCard(line, pricing),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _lines.add(_Line())),
                icon: const Icon(Icons.add),
                label: Text(context.t('Add line')),
              ),
            ),
            TextFormField(
              controller: _tax,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: context.t('Tax amount (optional)'),
                helperText: context.t('Leave empty to calculate GST'),
                helperMaxLines: 2,
              ),
              validator: _amountValidator,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _discount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: context.t('Discount amount'),
              ),
              validator: _amountValidator,
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dueDays,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(labelText: context.t('Due in days')),
              validator: (v) =>
                  int.tryParse(v ?? '') == null ? context.t('Required') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: context.t('Notes (optional)'),
              ),
            ),
            const SizedBox(height: 12),
            _totals(pricing.taxRate),
            const SizedBox(height: 8),
            WriteBuilder(
              builder: (context, run) => FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: run == null ? null : () => _submit(run, bookId),
                child: run == null
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        context.t(
                          widget.purchase ? 'Create draft' : 'Create Order',
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// What the order comes to as typed. The server's figures replace these
  /// once it is saved.
  Widget _totals(num companyRate) {
    final totals = orderTotals(
      lines: [
        for (final line in _lines)
          (
            quantity: _quantity(line),
            unitPrice: _parseAmount(line.unitPrice.text) ?? 0,
            taxRate: line.product?.taxRate ?? companyRate,
          ),
      ],
      discount: _parseAmount(_discount.text) ?? 0,
      taxOverride: _parseAmount(_tax.text),
    );
    return SectionCard(
      title: 'Estimate',
      children: [
        InfoRow('Subtotal', formatInr(totals.subtotal, decimals: 2)),
        InfoRow('Discount', formatInr(totals.discount, decimals: 2)),
        InfoRow('Tax', formatInr(totals.tax, decimals: 2)),
        InfoRow(
          'Final Order Value',
          formatInr(totals.total, decimals: 2),
          strong: true,
        ),
      ],
    );
  }

  Widget _lineCard(_Line line, _Pricing pricing) {
    return SectionCard(
      key: ObjectKey(line),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton(
              onPressed: () => _pickProduct(line, pricing),
              child: Text(context.t('Choose product')),
            ),
            OutlinedButton(
              onPressed: () => _pickStock(line),
              child: Text(context.t('Choose stock item')),
            ),
            if (_lines.length > 1)
              IconButton(
                tooltip: context.t('Remove line'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => setState(() {
                  _lines.remove(line);
                  line.dispose();
                }),
              ),
          ],
        ),
        if (line.product case final product?)
          InputChip(
            label: Text(product.name, overflow: TextOverflow.ellipsis),
            deleteButtonTooltipMessage: context.t('No catalog product'),
            onDeleted: () => setState(() => line.product = null),
          ),
        if (line.stock case final stock?)
          InputChip(
            label: Text(stock.name, overflow: TextOverflow.ellipsis),
            deleteButtonTooltipMessage: context.t('Custom item (manual)'),
            onDeleted: () => setState(() => line.stock = null),
          ),
        if (line.stock != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              context.t('{count} {unit} in stock', {
                'count': line.stock!.quantity,
                'unit': line.stock!.unit ?? '',
              }),
            ),
          ),
        const SizedBox(height: 8),
        TextFormField(
          controller: line.description,
          decoration: InputDecoration(labelText: context.t('Description')),
          validator: (v) =>
              (v?.trim().isEmpty ?? true) ? context.t('Required') : null,
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 2,
              child: TextFormField(
                controller: line.quantity,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(labelText: context.t('Qty')),
                validator: (v) => (int.tryParse(v ?? '') ?? 0) <= 0
                    ? context.t('Required')
                    : null,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: TextFormField(
                controller: line.unitPrice,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: context.t('Unit price'),
                  errorMaxLines: 3,
                ),
                validator: (v) => _amountValidator(v, required: true),
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: line.hsn,
          decoration: const InputDecoration(labelText: 'HSN / SAC'),
        ),
      ],
    );
  }
}
