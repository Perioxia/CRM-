import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

typedef StockAdjustment = ({int quantity, String note});

/// Collects how many to add or remove; the screen confirms before writing.
class AdjustDialog extends StatefulWidget {
  const AdjustDialog({super.key, required this.item, required this.add});

  final StockItem item;
  final bool add;

  @override
  State<AdjustDialog> createState() => _AdjustDialogState();
}

class _AdjustDialogState extends State<AdjustDialog> {
  final _quantity = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final quantity = int.tryParse(_quantity.text) ?? 0;
    return AlertDialog(
      scrollable: true,
      title: Text(context.t(widget.add ? 'Add stock' : 'Remove stock')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.item.name),
          InfoRow(
            'Available',
            '${widget.item.quantity} ${widget.item.unit ?? ''}',
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _quantity,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: context.t('Quantity')),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            decoration: InputDecoration(
              labelText: context.t('Note (optional)'),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        FilledButton(
          onPressed: quantity <= 0
              ? null
              : () => Navigator.pop(context, (
                  quantity: quantity,
                  note: _note.text.trim(),
                )),
          child: Text(context.t('Continue')),
        ),
      ],
    );
  }
}

class StockItemForm extends ConsumerStatefulWidget {
  const StockItemForm({super.key});

  @override
  ConsumerState<StockItemForm> createState() => _StockItemFormState();
}

class _StockItemFormState extends ConsumerState<StockItemForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _sku = TextEditingController();
  final _category = TextEditingController();
  final _unit = TextEditingController(text: 'pcs');
  final _price = TextEditingController(text: '0');
  final _quantity = TextEditingController(text: '0');
  final _reorder = TextEditingController(text: '0');

  @override
  void dispose() {
    for (final controller in [
      _name,
      _sku,
      _category,
      _unit,
      _price,
      _quantity,
      _reorder,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType? keyboard,
    String? Function(String text)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: context.t(label)),
      validator: check == null ? null : (value) => check(value!.trim()),
    ),
  );

  String? _count(String text) => (int.tryParse(text) ?? -1) < 0
      ? context.t('Enter a whole number, 0 or more')
      : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Add item'))),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _field(
                'Item Name',
                _name,
                check: (v) => v.isEmpty ? context.t('Required') : null,
              ),
              _field('SKU', _sku),
              _field('Category', _category),
              _field('Unit', _unit),
              _field(
                'Unit price',
                _price,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                check: (v) => (num.tryParse(v) ?? -1) < 0
                    ? context.t('Enter a number, 0 or more')
                    : null,
              ),
              _field(
                'Quantity',
                _quantity,
                keyboard: TextInputType.number,
                check: _count,
              ),
              _field(
                'Reorder level',
                _reorder,
                keyboard: TextInputType.number,
                check: _count,
              ),
              WriteBuilder(
                builder: (context, run) => SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(64, 48),
                    ),
                    onPressed: run == null
                        ? null
                        : () {
                            if (!_form.currentState!.validate()) return;
                            run(
                              () => ref
                                  .read(catalogRepositoryProvider)
                                  .createStockItem({
                                    'name': _name.text.trim(),
                                    'sku': _sku.text.trim(),
                                    'category': _category.text.trim(),
                                    'unit': _unit.text.trim(),
                                    'unit_price': num.parse(_price.text.trim()),
                                    'quantity': int.parse(
                                      _quantity.text.trim(),
                                    ),
                                    'reorder_level': int.parse(
                                      _reorder.text.trim(),
                                    ),
                                  }),
                              success: 'Stock item added',
                              onSuccess: () => Navigator.of(context).pop(),
                            );
                          },
                    child: Text(context.t('Add item')),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
