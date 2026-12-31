import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/data/repositories/commerce_settings_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/all_rows.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef _BookPrices = ({PriceBookDetail book, List<Product> products});

final _bookProvider = FutureProvider.autoDispose.family<_BookPrices, int>((
  ref,
  id,
) async {
  final settings = ref.watch(commerceSettingsRepositoryProvider);
  final catalog = ref.watch(catalogRepositoryProvider);
  final (book, products) = await (
    settings.priceBook(id),
    allRows(
      (skip, limit) =>
          catalog.products(skip: skip, limit: limit, activeOnly: true),
    ),
  ).wait;
  return (book: book, products: products);
});

/// The prices of one book: a box per active product, empty meaning list price.
class PriceBookScreen extends ConsumerWidget {
  const PriceBookScreen({super.key, required this.bookId});

  final int bookId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = ref.watch(_bookProvider(bookId));
    return Scaffold(
      appBar: AppBar(
        title: Text(
          value.whenOrNull(data: (data) => data.book.name) ??
              context.t('Price books'),
        ),
      ),
      body: AsyncView<_BookPrices>(
        value: value,
        onRetry: () => ref.invalidate(_bookProvider(bookId)),
        data: (data) => _Prices(bookId: bookId, data: data),
      ),
    );
  }
}

class _Prices extends ConsumerStatefulWidget {
  const _Prices({required this.bookId, required this.data});

  final int bookId;
  final _BookPrices data;

  @override
  ConsumerState<_Prices> createState() => _PricesState();
}

class _PricesState extends ConsumerState<_Prices> {
  late final _fields = {
    for (final product in widget.data.products)
      product.id: TextEditingController(
        text: switch (widget.data.book.prices[product.id]) {
          final price? => formatQuantity(price),
          null => '',
        },
      ),
  };

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  static num? _price(String text) =>
      num.tryParse(text.trim().replaceAll(',', ''));

  /// Every price the book should hold after saving. Prices of products not
  /// listed here (inactive ones) are kept as they are.
  Map<int, num>? _prices() {
    final prices = {...widget.data.book.prices};
    for (final MapEntry(:key, :value) in _fields.entries) {
      if (value.text.trim().isEmpty) {
        prices.remove(key);
        continue;
      }
      final price = _price(value.text);
      if (price == null || price < 0) return null;
      prices[key] = price;
    }
    return prices;
  }

  Future<void> _save(WriteRunner run) async {
    final prices = _prices();
    if (prices == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('Enter a number, 0 or more'))),
      );
      return;
    }
    final confirmed = await confirmAction(
      context,
      title: 'Save prices?',
      message: context.t('{name} will hold {count} prices.', {
        'name': widget.data.book.name,
        'count': prices.length,
      }),
      action: 'Save prices',
    );
    if (!confirmed || !mounted) return;
    await run(
      () => ref
          .read(commerceSettingsRepositoryProvider)
          .savePrices(widget.bookId, prices),
      success: 'Prices saved',
      onSuccess: () => ref.invalidate(_bookProvider(widget.bookId)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.data.products;
    if (products.isEmpty) {
      return Center(child: Text(context.t('No catalog items')));
    }
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: products.length,
            itemBuilder: (context, index) {
              final product = products[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      product.name,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      context.t('List price {price}', {
                        'price': formatInr(product.unitPrice),
                      }),
                    ),
                    TextField(
                      controller: _fields[product.id],
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: context.t('Book price'),
                        hintText: formatQuantity(product.unitPrice),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: WriteBuilder(
              builder: (context, run) => SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null ? null : () => _save(run),
                  child: Text(context.t('Save prices')),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
