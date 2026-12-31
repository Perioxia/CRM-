import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/models/deal.dart';
import 'package:perioxia_crm/data/repositories/deal_repository.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/presentation/record_picker.dart';
import 'package:perioxia_crm/features/deals/providers/deals_providers.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Creates a deal, or edits [deal].
class DealFormPage extends ConsumerStatefulWidget {
  const DealFormPage({super.key, this.deal, this.pipelineId});

  final Deal? deal;
  final int? pipelineId;

  @override
  ConsumerState<DealFormPage> createState() => _DealFormPageState();
}

class _DealFormPageState extends ConsumerState<DealFormPage> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.deal?.title);
  late final _amount = TextEditingController(
    text: plainAmount(widget.deal?.amount),
  );
  late final _probability = TextEditingController(
    text: widget.deal?.probability?.toString(),
  );
  late String? _expectedClose = widget.deal?.expectedClose;
  late int? _clientId = widget.deal?.clientId;
  String? _clientName;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _probability.dispose();
    super.dispose();
  }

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

  /// Only what changed: the server sends an approved deal back for approval
  /// whenever an amount arrives, even an unchanged one.
  Map<String, dynamic> _changes(Deal deal) {
    final title = _title.text.trim();
    final amountText = cleanAmount(_amount.text);
    final amount = amountText.isEmpty ? '0' : amountText;
    final probability = int.tryParse(_probability.text.trim());
    return {
      if (title != deal.title) 'title': title,
      if (num.parse(amount) != (deal.amount ?? 0)) 'amount': amount,
      if (probability != deal.probability) 'probability': probability,
      if (_expectedClose != deal.expectedClose)
        'expected_close': _expectedClose,
      if (_clientId != deal.clientId) 'client_id': _clientId,
    };
  }

  Map<String, dynamic> _newDeal() {
    final amount = cleanAmount(_amount.text);
    final probability = int.tryParse(_probability.text.trim());
    return {
      'title': _title.text.trim(),
      if (amount.isNotEmpty) 'amount': amount,
      'probability': ?probability,
      'expected_close': ?_expectedClose,
      'client_id': ?_clientId,
      'pipeline_id': ?widget.pipelineId,
    };
  }

  Future<void> _save() async {
    final repository = ref.read(dealRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    final deal = widget.deal;
    if (deal == null) {
      await repository.create(_newDeal());
    } else {
      final changes = _changes(deal);
      if (changes.isEmpty) return;
      await repository.update(deal.id, changes);
    }
    revision.bump();
  }

  String? _clientLabel(BuildContext context) {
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

  @override
  Widget build(BuildContext context) {
    final editing = widget.deal != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(editing ? 'Edit deal' : 'New Deal')),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextFormField(
                controller: _title,
                maxLength: 255,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(labelText: context.t('Title *')),
                validator: (value) => (value ?? '').trim().isEmpty
                    ? context.t('Title is required')
                    : null,
              ),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: context.t('Amount (₹, optional)'),
                ),
                validator: (value) {
                  if (cleanAmount(value ?? '').isEmpty) return null;
                  final error = amountError(value!);
                  return error == null ? null : context.t(error);
                },
              ),
              TextFormField(
                controller: _probability,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: context.t('Probability % (optional)'),
                  helperText: context.t('Blank uses the stage default'),
                  helperMaxLines: 3,
                ),
                validator: (value) {
                  final text = (value ?? '').trim();
                  if (text.isEmpty) return null;
                  final number = int.tryParse(text);
                  return number == null || number < 0 || number > 100
                      ? context.t('Enter a whole number from 0 to 100')
                      : null;
                },
              ),
              DateField(
                label: 'Expected Close',
                value: _expectedClose,
                onChanged: (value) => setState(() => _expectedClose = value),
              ),
              PickerField(
                label: 'Client',
                value: _clientLabel(context),
                onTap: _pickClient,
                onClear: () => setState(() {
                  _clientId = null;
                  _clientName = null;
                }),
              ),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null
                      ? null
                      : () {
                          if (!_form.currentState!.validate()) return;
                          final navigator = Navigator.of(context);
                          run(
                            _save,
                            success: editing ? 'Deal updated' : 'Deal created',
                            onSuccess: navigator.pop,
                          );
                        },
                  child: Text(context.t(editing ? 'Save' : 'Add Deal')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
