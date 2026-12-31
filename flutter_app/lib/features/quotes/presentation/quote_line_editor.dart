import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';

/// What has been typed into one line of a new quote.
class QuoteLineDraft {
  final description = TextEditingController();
  final quantity = TextEditingController(text: '1');
  final price = TextEditingController();
  final hsn = TextEditingController();
  ProductRef? product;

  /// The request body of the line. A blank price leaves a product to the
  /// company's price list, and a blank description or HSN to the product.
  Map<String, dynamic> toJson() {
    final unitPrice = cleanAmount(price.text);
    final code = hsn.text.trim();
    return {
      'description': description.text.trim(),
      'quantity': int.parse(quantity.text.trim()),
      if (unitPrice.isNotEmpty) 'unit_price': unitPrice,
      if (product != null) 'product_id': product!.id,
      if (code.isNotEmpty) 'hsn': code,
    };
  }

  void dispose() {
    description.dispose();
    quantity.dispose();
    price.dispose();
    hsn.dispose();
  }
}

class QuoteLineEditor extends StatelessWidget {
  const QuoteLineEditor({
    super.key,
    required this.line,
    required this.number,
    required this.onPickProduct,
    required this.onClearProduct,
    this.onRemove,
  });

  final QuoteLineDraft line;
  final int number;
  final VoidCallback onPickProduct;
  final VoidCallback onClearProduct;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final product = line.product;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.t('Item {number}', {'number': number}),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (onRemove != null)
                  IconButton(
                    tooltip: context.t('Remove row'),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: onRemove,
                  ),
              ],
            ),
            PickerField(
              label: 'Catalog product',
              value: product?.name,
              onTap: onPickProduct,
              onClear: onClearProduct,
            ),
            TextFormField(
              controller: line.description,
              maxLength: 255,
              decoration: InputDecoration(
                labelText: context.t('Description'),
                counterText: '',
              ),
              validator: (value) =>
                  line.product == null && (value ?? '').trim().isEmpty
                  ? context.t('Required')
                  : null,
            ),
            TextFormField(
              controller: line.quantity,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: context.t('Quantity')),
              validator: (value) {
                final count = int.tryParse((value ?? '').trim());
                return count == null || count <= 0 || count > 1000000
                    ? context.t('Enter a whole number above 0')
                    : null;
              },
            ),
            TextFormField(
              controller: line.price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: context.t('Unit price (₹, before tax)'),
                helperText: product == null
                    ? null
                    : context.t(
                        'Blank uses your price list. List price {amount}',
                        {'amount': formatInr(product.unitPrice)},
                      ),
                helperMaxLines: 3,
              ),
              validator: (value) {
                if (cleanAmount(value ?? '').isEmpty) {
                  return line.product == null ? context.t('Required') : null;
                }
                final error = amountError(value!);
                return error == null ? null : context.t(error);
              },
            ),
            TextFormField(
              controller: line.hsn,
              maxLength: 20,
              decoration: InputDecoration(
                labelText: context.t('HSN or SAC code'),
                counterText: '',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
