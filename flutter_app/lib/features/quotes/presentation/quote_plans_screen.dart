import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/commerce_settings_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart'
    show amountError, cleanAmount;
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/quotes/providers/quotes_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

final _plansProvider = FutureProvider.autoDispose<List<ManagedPlan>>(
  (ref) => ref.watch(commerceSettingsRepositoryProvider).quotePlans(),
);

/// Saved plans that sales pick in the quotation form
/// (`/settings/quote-plans`). Only the admin and the MD change them.
class QuotePlansScreen extends ConsumerStatefulWidget {
  const QuotePlansScreen({super.key});

  @override
  ConsumerState<QuotePlansScreen> createState() => _QuotePlansScreenState();
}

class _QuotePlansScreenState extends ConsumerState<QuotePlansScreen> {
  bool _busy = false;

  void _reload() {
    ref.invalidate(_plansProvider);
    ref.invalidate(quotePlansProvider);
  }

  Future<void> _delete(ManagedPlan row) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete plan?',
      message: context.t('Delete the plan {name}. This cannot be undone.', {
        'name': row.plan.name,
      }),
      action: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    await runWrite(
      context,
      () => ref
          .read(commerceSettingsRepositoryProvider)
          .deleteQuotePlan(row.plan.id),
      success: 'Plan deleted',
    );
    if (!mounted) return;
    _reload();
    setState(() => _busy = false);
  }

  Future<void> _add() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const _PlanForm(),
      ),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final canChange = role == AppRole.admin || role == AppRole.md;
    final plans = ref.watch(_plansProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Quote plans'))),
      floatingActionButton: canChange
          ? FloatingActionButton.extended(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text(context.t('Add plan')),
            )
          : null,
      body: AsyncView<List<ManagedPlan>>(
        value: plans,
        onRetry: () => ref.invalidate(_plansProvider),
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No plans yet.',
        emptyIcon: Icons.inventory_outlined,
        data: (list) => RefreshIndicator(
          onRefresh: () => settleRefresh(ref.refresh(_plansProvider.future)),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              for (final row in list)
                _card(row, canChange, _busy || plans.isLoading),
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(ManagedPlan row, bool canChange, bool busy) {
    final plan = row.plan;
    return SectionCard(
      children: [
        Text(plan.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        if (plan.tagline != null) Text(plan.tagline!),
        Text(
          [
            '${formatInr(plan.defaultFee)} '
                '${context.t(plan.feeInclusive ? 'incl. GST' : '+ GST')}',
            context.t(
              plan.billingInterval == 'monthly' ? 'Monthly' : 'One time',
            ),
            if (!row.isActive) context.t('Inactive'),
          ].join(' · '),
          style: TextStyle(color: context.desk.textSecondary),
        ),
        if (plan.scopeText != null) Text(plan.scopeText!),
        if (canChange)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              style: TextButton.styleFrom(foregroundColor: context.desk.error),
              onPressed: busy ? null : () => _delete(row),
              child: Text(context.t('Delete')),
            ),
          ),
      ],
    );
  }
}

class _PlanForm extends ConsumerStatefulWidget {
  const _PlanForm();

  @override
  ConsumerState<_PlanForm> createState() => _PlanFormState();
}

class _PlanFormState extends ConsumerState<_PlanForm> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _tagline = TextEditingController();
  final _fee = TextEditingController();
  final _scope = TextEditingController();
  String _billing = 'monthly';
  bool _inclusive = true;

  @override
  void dispose() {
    for (final controller in [_name, _tagline, _fee, _scope]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _save(WriteRunner run) {
    if (!_form.currentState!.validate()) return;
    String? text(TextEditingController field) =>
        field.text.trim().isEmpty ? null : field.text.trim();
    final repository = ref.read(commerceSettingsRepositoryProvider);
    final body = {
      'name': _name.text.trim(),
      'tagline': text(_tagline),
      'billing_interval': _billing,
      'default_fee': cleanAmount(_fee.text),
      'fee_inclusive': _inclusive,
      'scope_text': text(_scope),
      'is_active': true,
    };
    run(
      () => repository.createQuotePlan(body),
      success: 'Plan saved',
      onSuccess: () => Navigator.of(context).pop(),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboard,
    String? Function(String text)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      maxLength: maxLength,
      minLines: 1,
      maxLines: maxLines,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: context.t(label), counterText: ''),
      validator: check == null
          ? null
          : (value) {
              final error = check(value!.trim());
              return error == null ? null : context.t(error);
            },
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Add plan'))),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                'Name',
                _name,
                maxLength: 200,
                check: (v) => v.isEmpty ? 'Required' : null,
              ),
              _field('Tagline', _tagline),
              _field(
                'Default fee (₹)',
                _fee,
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                check: amountError,
              ),
              DropdownButtonFormField<String>(
                initialValue: _billing,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.t('Billing')),
                items: [
                  DropdownMenuItem(
                    value: 'monthly',
                    child: Text(context.t('Monthly')),
                  ),
                  DropdownMenuItem(
                    value: 'one_time',
                    child: Text(context.t('One time')),
                  ),
                ],
                onChanged: (value) => _billing = value!,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.t('Default fee includes GST')),
                value: _inclusive,
                onChanged: (value) => setState(() => _inclusive = value),
              ),
              _field('Scope (one bullet per line)', _scope, maxLines: 8),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null ? null : () => _save(run),
                  child: Text(context.t('Save plan')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
