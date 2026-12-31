import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/models/quote.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/data/repositories/quote_repository.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/presentation/record_picker.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/quotes/presentation/quote_line_editor.dart';
import 'package:perioxia_crm/features/quotes/providers/pdf_share.dart';
import 'package:perioxia_crm/features/quotes/providers/quotes_providers.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// A new quotation from a plan and a fee, as on the web, or from line items.
/// A client or deal given by the caller cannot be changed.
class QuoteWizardScreen extends ConsumerStatefulWidget {
  const QuoteWizardScreen({super.key, this.clientId, this.dealId});

  final int? clientId;
  final int? dealId;

  @override
  ConsumerState<QuoteWizardScreen> createState() => _QuoteWizardScreenState();
}

class _QuoteWizardScreenState extends ConsumerState<QuoteWizardScreen> {
  final _form = GlobalKey<FormState>();
  final _planName = TextEditingController();
  final _fee = TextEditingController();
  final _project = TextEditingController();
  final _website = TextEditingController();
  final _validity = TextEditingController();
  final _summary = TextEditingController();
  final _scope = TextEditingController();
  final _title = TextEditingController();
  final _notes = TextEditingController();
  final _lines = [QuoteLineDraft()];

  bool _itemised = false;
  late int? _clientId = widget.clientId;
  String? _clientName;
  late int? _dealId = widget.dealId;
  String? _dealTitle;
  int? _dealClientId;
  int? _planId;
  String _billing = 'monthly';
  bool _inclusive = true;
  String? _problem;

  @override
  void dispose() {
    for (final controller in [
      _planName,
      _fee,
      _project,
      _website,
      _validity,
      _summary,
      _scope,
      _title,
      _notes,
    ]) {
      controller.dispose();
    }
    for (final line in _lines) {
      line.dispose();
    }
    super.dispose();
  }

  /// Picks made under another team or user must not be sent.
  void _forgetPicks() => setState(() {
    _clientId = widget.clientId;
    _clientName = null;
    _dealId = widget.dealId;
    _dealTitle = null;
    _dealClientId = null;
    _planId = null;
    for (final line in _lines) {
      line.product = null;
    }
  });

  Future<void> _pickClient() async {
    final repository = ref.read(dealRepositoryProvider);
    final client = await pickRecord<ClientRef>(
      context,
      title: 'Select client',
      fetch: (search, skip, limit) =>
          repository.clients(search: search, skip: skip, limit: limit),
      label: (client) => client.name,
      detail: (client) => client.company,
    );
    if (client == null || !mounted) return;
    setState(() {
      _clientId = client.id;
      _clientName = client.name;
    });
  }

  Future<void> _pickDeal() async {
    final repository = ref.read(dealRepositoryProvider);
    final deal = await pickRecord<Deal>(
      context,
      title: 'Select deal',
      searchable: false,
      fetch: (_, skip, limit) => repository.list(skip: skip, limit: limit),
      label: (deal) => deal.title,
      detail: (deal) => '${deal.stageName ?? ''} · ${formatInr(deal.amount)}',
    );
    if (deal == null || !mounted) return;
    setState(() {
      _dealId = deal.id;
      _dealTitle = deal.title;
      _dealClientId = deal.clientId;
      _clientId ??= deal.clientId;
    });
  }

  Future<void> _pickProduct(QuoteLineDraft line) async {
    final repository = ref.read(dealRepositoryProvider);
    final product = await pickRecord<ProductRef>(
      context,
      title: 'Select product',
      fetch: (search, skip, limit) =>
          repository.products(search: search, skip: skip, limit: limit),
      label: (product) => product.name,
      detail: (product) =>
          [?product.sku, formatInr(product.unitPrice)].join(' · '),
    );
    if (product == null || !mounted) return;
    setState(() {
      line.product = product;
      line.description.text = product.name;
      line.price.clear();
    });
  }

  void _usePlan(QuotePlan? plan) => setState(() {
    _planId = plan?.id;
    if (plan == null) return;
    _planName.text = plan.name;
    _fee.text = plainAmount(plan.defaultFee);
    _inclusive = plan.feeInclusive;
    _billing = plan.billingInterval;
    _scope.text = plan.scopeText ?? '';
    if (_project.text.isEmpty) _project.text = plan.tagline ?? plan.name;
  });

  Map<String, dynamic> _payload() {
    String? text(TextEditingController controller) {
      final value = controller.text.trim();
      return value.isEmpty ? null : value;
    }

    final days = int.tryParse(_validity.text.trim());
    final common = {
      'client_id': _clientId,
      'deal_id': ?_dealId,
      'billing_interval': _billing,
      'validity_days': ?days,
      'project': ?text(_project),
      'website': ?text(_website),
    };
    if (_itemised) {
      return {
        ...common,
        'title': ?text(_title),
        'notes': ?text(_notes),
        'fee_inclusive': false,
        'items': [for (final line in _lines) line.toJson()],
      };
    }
    return {
      ...common,
      'plan_id': ?_planId,
      'plan_name': _planName.text.trim(),
      'title': _planName.text.trim(),
      'fee': cleanAmount(_fee.text),
      'fee_inclusive': _inclusive,
      'executive_summary': ?text(_summary),
      'scope_text': ?text(_scope),
    };
  }

  String? _selectionProblem() {
    if (_clientId == null) return 'Select a client.';
    if (_dealClientId != null && _dealClientId != _clientId) {
      return 'That deal belongs to a different client.';
    }
    return null;
  }

  Future<void> _submit(WriteRunner run) async {
    final valid = _form.currentState!.validate();
    final problem =
        _selectionProblem() ?? (valid ? null : 'Check the highlighted fields.');
    setState(() => _problem = problem);
    if (problem != null) return;
    final repository = ref.read(quoteRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    final router = GoRouter.of(context);
    final share = ref.read(pdfSharerProvider);
    // iPads need somewhere to open the share sheet from.
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null || !box.hasSize
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final messenger = ScaffoldMessenger.of(context);
    final pdfFailed = context.t(
      'The quotation was created, but its PDF could not be shared. Use Share PDF to try again.',
    );
    Quote? created;
    await run(
      () async {
        created = await repository.create(_payload());
        revision.bump();
      },
      success: 'Quotation created',
      onSuccess: () {
        router.pushReplacement('/quotes/${created!.id}');
        unawaited(
          repository
              .pdf(created!.id)
              .then((bytes) => share(bytes, '${created!.number}.pdf', origin))
              .catchError((Object error) {
                debugPrint('Quote PDF not shared: $error');
                if (messenger.mounted) {
                  messenger.showSnackBar(SnackBar(content: Text(pdfFailed)));
                }
              }),
        );
      },
    );
  }

  String? _clientLabel() {
    final id = _clientId;
    if (id == null) return null;
    if (_clientName != null) return _clientName;
    final fallback = context.t('Client #{id}', {'id': id});
    return ref
        .watch(clientRefProvider(id))
        .when(
          data: (client) => client.name,
          loading: () => fallback,
          error: (_, _) => fallback,
        );
  }

  Widget _text(
    TextEditingController controller,
    String label, {
    int? maxLength,
    int maxLines = 1,
    TextInputType? keyboard,
    String? helper,
    String? Function(String)? validator,
  }) => TextFormField(
    controller: controller,
    maxLength: maxLength,
    minLines: 1,
    maxLines: maxLines,
    keyboardType: keyboard,
    decoration: InputDecoration(
      labelText: context.t(label),
      helperText: helper == null ? null : context.t(helper),
      helperMaxLines: 3,
      counterText: '',
    ),
    validator: validator == null
        ? null
        : (value) {
            final error = validator((value ?? '').trim());
            return error == null ? null : context.t(error);
          },
  );

  List<Widget> _planFields() {
    final plans = ref.watch(quotePlansProvider);
    return [
      plans.when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => ErrorBanner(
          message: context.t(errorMessage(error)),
          onRetry: () => ref.invalidate(quotePlansProvider),
        ),
        data: (plans) => DropdownButtonFormField<int>(
          key: ValueKey('plan-$_planId'),
          initialValue: _planId ?? 0,
          isExpanded: true,
          decoration: InputDecoration(labelText: context.t('Plan')),
          items: [
            DropdownMenuItem(
              value: 0,
              child: Text(context.t('Custom / one-off')),
            ),
            for (final plan in plans)
              DropdownMenuItem(
                value: plan.id,
                child: Text(
                  '${plan.name} · ${formatInr(plan.defaultFee)}',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (id) =>
              _usePlan(plans.where((plan) => plan.id == id).firstOrNull),
        ),
      ),
      _text(
        _planName,
        'Plan name',
        maxLength: 200,
        validator: (value) => value.isEmpty ? 'Required' : null,
      ),
      _text(
        _fee,
        'Fee (₹)',
        keyboard: const TextInputType.numberWithOptions(decimal: true),
        validator: amountError,
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(context.t('Fee includes GST')),
        value: _inclusive,
        onChanged: (value) => setState(() => _inclusive = value),
      ),
    ];
  }

  List<Widget> _itemFields() => [
    _text(_title, 'Title (optional)', maxLength: 200),
    for (final (index, line) in _lines.indexed)
      QuoteLineEditor(
        key: ObjectKey(line),
        line: line,
        number: index + 1,
        onPickProduct: () => _pickProduct(line),
        onClearProduct: () => setState(() => line.product = null),
        onRemove: _lines.length == 1
            ? null
            : () {
                setState(() => _lines.remove(line));
                WidgetsBinding.instance.addPostFrameCallback(
                  (_) => line.dispose(),
                );
              },
      ),
    OutlinedButton.icon(
      onPressed: () => setState(() => _lines.add(QuoteLineDraft())),
      icon: const Icon(Icons.add),
      label: Text(context.t('Add item')),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => _forgetPicks());
    final dealLabel =
        _dealTitle ??
        (_dealId == null ? null : context.t('Deal #{id}', {'id': _dealId}));
    return Scaffold(
      appBar: AppBar(title: Text(context.t('New quotation'))),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              Wrap(
                spacing: 8,
                children: [
                  for (final (itemised, label) in const [
                    (false, 'Plan or fee'),
                    (true, 'Line items'),
                  ])
                    ChoiceChip(
                      label: Text(context.t(label)),
                      selected: _itemised == itemised,
                      onSelected: (_) => setState(() {
                        _itemised = itemised;
                        _billing = itemised ? 'one_time' : 'monthly';
                      }),
                    ),
                ],
              ),
              PickerField(
                label: 'Client',
                value: _clientLabel(),
                onTap: widget.clientId == null ? _pickClient : null,
              ),
              PickerField(
                label: 'Deal (optional)',
                value: dealLabel,
                onTap: widget.dealId == null ? _pickDeal : null,
                onClear: widget.dealId == null
                    ? () => setState(() {
                        _dealId = null;
                        _dealTitle = null;
                        _dealClientId = null;
                      })
                    : null,
              ),
              if (_itemised) ..._itemFields() else ..._planFields(),
              DropdownButtonFormField<String>(
                key: ValueKey('billing-$_billing'),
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
                onChanged: (value) =>
                    setState(() => _billing = value ?? _billing),
              ),
              _text(_project, 'Project', maxLength: 255),
              _text(
                _website,
                'Website',
                maxLength: 500,
                keyboard: TextInputType.url,
              ),
              _text(
                _validity,
                'Validity (days)',
                keyboard: TextInputType.number,
                helper: 'Blank uses the company default',
                validator: (value) {
                  if (value.isEmpty) return null;
                  final days = int.tryParse(value);
                  return days == null || days < 1 || days > 3650
                      ? 'Enter a whole number above 0'
                      : null;
                },
              ),
              if (_itemised)
                _text(_notes, 'Notes (optional)', maxLines: 5)
              else ...[
                _text(_summary, 'Executive summary', maxLines: 6),
                _text(_scope, 'Scope (one bullet per line)', maxLines: 8),
              ],
              Text(
                context.t(
                  'Tax and totals are calculated by the server and shown after you create the quotation.',
                ),
                style: TextStyle(
                  fontSize: 13,
                  color: context.desk.textSecondary,
                ),
              ),
              if (_problem != null)
                Text(
                  context.t(_problem!),
                  style: TextStyle(color: context.desk.error),
                ),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null ? null : () => _submit(run),
                  child: Text(context.t('Create quotation')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
