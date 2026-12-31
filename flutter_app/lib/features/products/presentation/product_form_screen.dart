import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/picker_screen.dart';
import 'package:perioxia_crm/features/products/products_common.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Create, or with [product] edit.
class ProductFormScreen extends ConsumerStatefulWidget {
  const ProductFormScreen({super.key, this.product});

  final Product? product;

  static Future<void> open(BuildContext context, {Product? product}) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => ProductFormScreen(product: product),
        ),
      );

  @override
  ConsumerState<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends ConsumerState<ProductFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _existing = widget.product;
  late final _name = TextEditingController(text: _existing?.name);
  late final _sku = TextEditingController(text: _existing?.sku);
  late final _unit = TextEditingController(text: _existing?.unit);
  late final _price = TextEditingController(
    text: _existing == null ? '' : formatQuantity(_existing.unitPrice),
  );
  late final _tax = TextEditingController(
    text: _existing == null ? '18' : formatQuantity(_existing.taxRate),
  );
  late final _hsn = TextEditingController(text: _existing?.hsn);
  late String? _kind = _existing?.kind;
  late String _interval = _existing?.billingInterval ?? 'monthly';
  StockItem? _stock;
  late bool _keepLink = _existing?.stockItemId != null;

  @override
  void dispose() {
    for (final controller in [_name, _sku, _unit, _price, _tax, _hsn]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickStock() async {
    final picked = await pickFrom<StockItem>(
      context,
      title: 'Choose stock item',
      fetch: (search, skip, limit) => ref
          .read(catalogRepositoryProvider)
          .stock(search: search, skip: skip, limit: limit),
      label: (s) => s.name,
      detail: (s) => '${s.quantity} ${s.unit ?? ''}',
    );
    if (picked != null && mounted) setState(() => _stock = picked);
  }

  Map<String, dynamic> _payload(String kind) {
    final editing = _existing != null;
    final sku = _sku.text.trim();
    final hsn = _hsn.text.trim();
    final unit = _unit.text.trim();
    return {
      'name': _name.text.trim(),
      // An empty string clears the field on update.
      'sku': editing || sku.isNotEmpty ? sku : null,
      'kind': kind,
      'unit': unit.isEmpty ? defaultUnits[kind] : unit,
      'unit_price': num.parse(_price.text.trim()),
      'tax_rate': num.parse(_tax.text.trim()),
      'hsn': editing || hsn.isNotEmpty ? hsn : null,
      if (kind == 'subscription') 'billing_interval': _interval,
      if (kind == 'goods' && _stock != null) 'stock_item_id': _stock!.id,
      if (_existing?.stockItemId != null && _stock == null && !_keepLink)
        'clear_stock_item': true,
    };
  }

  void _save(WriteRunner run, String kind) {
    if (!_form.currentState!.validate()) return;
    final repository = ref.read(catalogRepositoryProvider);
    final body = _payload(kind);
    run(
      () => _existing == null
          ? repository.createProduct(body)
          : repository.updateProduct(_existing.id, body),
      success: 'Product saved',
      onSuccess: () => Navigator.of(context).pop(),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool number = false,
    String? Function(String text)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(labelText: context.t(label)),
      validator: check == null ? null : (value) => check(value!.trim()),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final kinds = writableKinds(appRoleOf(ref.watch(authProvider).user));
    final kind = _kind ?? (kinds.contains('goods') ? 'goods' : 'service');
    final linked = _stock != null || _keepLink;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.t(_existing == null ? 'Add product' : 'Edit product'),
        ),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final option in kinds)
                    ChoiceChip(
                      label: Text(context.t(kindLabels[option]!)),
                      selected: option == kind,
                      onSelected: (_) => setState(() => _kind = option),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _field(
                'Name',
                _name,
                check: (v) => v.isEmpty ? context.t('Required') : null,
              ),
              _field('SKU', _sku),
              _field('Unit', _unit),
              _field(
                kind == 'subscription' ? 'Price / period' : 'Price',
                _price,
                number: true,
                check: (v) => (num.tryParse(v) ?? -1) < 0
                    ? context.t('Enter a number, 0 or more')
                    : null,
              ),
              _field(
                'Tax %',
                _tax,
                number: true,
                check: (v) {
                  final rate = num.tryParse(v) ?? -1;
                  return rate < 0 || rate > 100
                      ? context.t('Enter a number from 0 to 100')
                      : null;
                },
              ),
              _field('HSN / SAC', _hsn),
              if (kind == 'subscription')
                DropdownButtonFormField<String>(
                  initialValue: _interval,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.t('Billing')),
                  items: [
                    for (final value in billingIntervals)
                      DropdownMenuItem(
                        value: value,
                        child: Text(context.t(intervalLabels[value]!)),
                      ),
                  ],
                  onChanged: (value) => _interval = value!,
                ),
              if (kind == 'goods') ...[
                OutlinedButton.icon(
                  onPressed: _pickStock,
                  icon: const Icon(Icons.inventory_2_outlined, size: 18),
                  label: Text(
                    _stock?.name ??
                        context.t(
                          linked ? 'Stock linked' : 'Link stock (optional)',
                        ),
                  ),
                ),
                if (linked)
                  TextButton(
                    onPressed: () => setState(() {
                      _stock = null;
                      _keepLink = false;
                    }),
                    child: Text(context.t('Remove stock link')),
                  ),
              ],
              const SizedBox(height: 16),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null ? null : () => _save(run, kind),
                  child: Text(context.t('Save')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
