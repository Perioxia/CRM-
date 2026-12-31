import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/catalog.dart';
import 'package:perioxia_crm/data/repositories/catalog_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/products/presentation/product_form_screen.dart';
import 'package:perioxia_crm/features/products/products_common.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

class ProductsScreen extends ConsumerStatefulWidget {
  const ProductsScreen({super.key});

  @override
  ConsumerState<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends ConsumerState<ProductsScreen> {
  String _search = '';
  String? _kind;

  late final _controller = PagedListController<Product>(
    (skip, limit) => ref
        .read(catalogRepositoryProvider)
        .products(skip: skip, limit: limit, search: _search, kind: _kind),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open(int id) async {
    await context.push('/products/$id');
    if (mounted) await _controller.refresh();
  }

  Future<void> _create() async {
    await ProductFormScreen.open(context);
    if (mounted) await _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = writableKinds(appRoleOf(ref.watch(authProvider).user))
        .isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: Text(context.t('Products'))),
      floatingActionButton: canAdd
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: Text(context.t('Add product')),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: SearchField(
              hint: 'Search by name or SKU',
              onChanged: (value) {
                _search = value;
                _controller.reload();
              },
            ),
          ),
          FilterChips<String?>(
            options: [
              (null, 'All'),
              for (final kind in productKinds) (kind, kindLabels[kind]!),
            ],
            selected: _kind,
            onSelected: (kind) {
              setState(() => _kind = kind);
              _controller.reload();
            },
          ),
          Expanded(
            child: PagedListView<Product>(
              controller: _controller,
              emptyTitle: 'No catalog items',
              emptyIcon: Icons.shopping_bag_outlined,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
              itemBuilder: (context, product) => _card(context, product),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, Product product) {
    final interval = intervalLabels[product.billingInterval];
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(product.id),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                product.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                [
                  context.t(kindLabels[product.kind] ?? product.kind),
                  if (interval != null) context.t(interval),
                  ?product.sku,
                ].join(' · '),
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text(
                    '${formatInr(product.unitPrice)} · '
                    'GST ${formatQuantity(product.taxRate)}%',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (!product.isActive)
                    StatusBadge(
                      label: 'Inactive',
                      color: context.desk.textMuted,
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
