import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/commerce_settings_repository.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

final _thresholdsProvider = FutureProvider.autoDispose<ApprovalThresholds>(
  (ref) => ref.watch(commerceSettingsRepositoryProvider).approvalThresholds(),
);

/// Deal and discount approval thresholds (`/settings/approvals`).
class ApprovalSettingsScreen extends ConsumerWidget {
  const ApprovalSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Deal & discount approvals'))),
      body: AsyncView<ApprovalThresholds>(
        value: ref.watch(_thresholdsProvider),
        onRetry: () => ref.invalidate(_thresholdsProvider),
        data: _ThresholdForm.new,
      ),
    );
  }
}

class _ThresholdForm extends ConsumerStatefulWidget {
  const _ThresholdForm(this.current);

  final ApprovalThresholds current;

  @override
  ConsumerState<_ThresholdForm> createState() => _ThresholdFormState();
}

class _ThresholdFormState extends ConsumerState<_ThresholdForm> {
  final _form = GlobalKey<FormState>();
  late final _deal = TextEditingController(
    text: switch (num.tryParse(widget.current.dealAmount ?? '')) {
      final amount? => formatQuantity(amount),
      null => '',
    },
  );
  late final _discount = TextEditingController(
    text: switch (widget.current.discountPercent) {
      final percent? => formatQuantity(percent),
      null => '',
    },
  );

  @override
  void dispose() {
    _deal.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<void> _save(WriteRunner run) async {
    if (!_form.currentState!.validate()) return;
    final deal = _deal.text.trim();
    final discount = _discount.text.trim();
    final off = context.t('Off');
    final confirmed = await confirmAction(
      context,
      title: 'Save thresholds?',
      message: context.t('Deal amount: {deal}. Discount: {discount}.', {
        'deal': deal.isEmpty ? off : '₹$deal',
        'discount': discount.isEmpty ? off : '$discount%',
      }),
      action: 'Save thresholds',
    );
    if (!confirmed || !mounted) return;
    final repository = ref.read(commerceSettingsRepositoryProvider);
    await run(
      () => repository.saveApprovalThresholds(
        dealAmount: deal.isEmpty ? null : deal,
        discountPercent: discount.isEmpty ? null : num.parse(discount),
      ),
      success: 'Thresholds saved',
      onSuccess: () => ref.invalidate(_thresholdsProvider),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    num? maximum,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: context.t(label),
        hintText: context.t('Leave empty to disable'),
      ),
      validator: (value) {
        if (value!.trim().isEmpty) return null;
        final number = num.tryParse(value.trim());
        if (number == null || number < 0) {
          return context.t('Enter a number, 0 or more');
        }
        return maximum != null && number > maximum
            ? context.t('Enter a number from 0 to 100')
            : null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t(
                'Large deals and deep quote discounts require admin/MD approval before close or accept.',
              ),
              style: TextStyle(color: context.desk.textSecondary),
            ),
            const SizedBox(height: 16),
            _field('Deal amount threshold (₹)', _deal),
            _field('Max discount off list (%)', _discount, maximum: 100),
            WriteBuilder(
              builder: (context, run) => FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
                onPressed: run == null ? null : () => _save(run),
                child: Text(context.t('Save thresholds')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
