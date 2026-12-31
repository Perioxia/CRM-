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
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class ProductDetailScreen extends ConsumerWidget {
  const ProductDetailScreen({super.key, required this.productId});

  final int productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final product = ref.watch(productProvider(productId));
    final writable = writableKinds(appRoleOf(ref.watch(authProvider).user));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Product'))),
      body: AsyncView<Product>(
        value: product,
        onRetry: () => ref.invalidate(productProvider(productId)),
        data: (item) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _facts(context, item),
            if (writable.contains(item.kind))
              _actions(context, ref, item, product.isLoading),
          ],
        ),
      ),
    );
  }

  Widget _facts(BuildContext context, Product item) {
    final interval = intervalLabels[item.billingInterval];
    return SectionCard(
      children: [
        Text(item.name, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        InfoRow('Type', context.t(kindLabels[item.kind] ?? item.kind)),
        if (interval != null) InfoRow('Billing', context.t(interval)),
        InfoRow('SKU', item.sku ?? '—'),
        InfoRow('Unit', item.unit ?? '—'),
        InfoRow('Price', formatInr(item.unitPrice)),
        InfoRow('Tax %', '${formatQuantity(item.taxRate)}%'),
        InfoRow('HSN / SAC', item.hsn ?? '—'),
        if (item.stockItemId != null)
          InfoRow(
            'Linked stock',
            item.stockQuantity == null
                ? '—'
                : formatQuantity(item.stockQuantity!),
          ),
        InfoRow('Status', context.t(item.isActive ? 'Active' : 'Inactive')),
      ],
    );
  }

  Widget _actions(
    BuildContext context,
    WidgetRef ref,
    Product item,
    bool reloading,
  ) {
    return WriteBuilder(
      builder: (context, run) {
        final enabled = run != null && !reloading;
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: enabled
                  ? () async {
                      await ProductFormScreen.open(context, product: item);
                      if (context.mounted) {
                        ref.invalidate(productProvider(productId));
                      }
                    }
                  : null,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(context.t('Edit')),
            ),
            if (item.isActive)
              OutlinedButton(
                onPressed: enabled
                    ? () => _deactivate(context, ref, run, item)
                    : null,
                child: Text(context.t('Deactivate')),
              ),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: context.desk.error,
              ),
              onPressed: enabled
                  ? () => _delete(context, ref, run, item)
                  : null,
              child: Text(context.t('Delete')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deactivate(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Product item,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Deactivate product?',
      message: context.t('{name} will stay on past quotes and invoices.', {
        'name': item.name,
      }),
      action: 'Deactivate',
    );
    if (!confirmed) return;
    await run(
      () => ref.read(catalogRepositoryProvider).updateProduct(item.id, {
        'is_active': false,
      }),
      success: 'Product deactivated',
      onSuccess: () => ref.invalidate(productProvider(item.id)),
    );
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
    Product item,
  ) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete product?',
      message: context.t(
        'Delete {name}. This fails if it is used on a quote or invoice.',
        {'name': item.name},
      ),
      action: 'Delete',
      destructive: true,
    );
    if (!confirmed) return;
    await run(
      () => ref.read(catalogRepositoryProvider).deleteProduct(item.id),
      success: 'Product deleted',
      onSuccess: () => context.pop(),
    );
  }
}
