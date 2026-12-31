import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';
import 'package:perioxia_crm/features/finance/presentation/ledger_values.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Adds an entry, or edits [row].
class LedgerEntryForm extends ConsumerStatefulWidget {
  const LedgerEntryForm({
    super.key,
    required this.slug,
    required this.columns,
    this.row,
  });

  final String slug;
  final List<LedgerColumn> columns;
  final Map<String, dynamic>? row;

  @override
  ConsumerState<LedgerEntryForm> createState() => _LedgerEntryFormState();
}

class _LedgerEntryFormState extends ConsumerState<LedgerEntryForm> {
  final _form = GlobalKey<FormState>();
  late final _fields = {
    for (final column in widget.columns)
      column.key: TextEditingController(text: _initial(column)),
  };

  String _initial(LedgerColumn column) {
    final row = widget.row;
    if (row != null) return '${row[column.key] ?? ''}';
    return column.key == 'date' ? formatApiDate(DateTime.now()) : '';
  }

  @override
  void dispose() {
    for (final controller in _fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Object _value(LedgerColumn column) {
    final text = _fields[column.key]!.text.trim();
    if (column.type != 'number' || text.isEmpty) return text;
    return num.parse(text);
  }

  /// An update replaces the entry, so untouched fields keep their stored value.
  Map<String, dynamic> _data() {
    final row = widget.row;
    if (row == null) {
      return {for (final c in widget.columns) c.key: _value(c)};
    }
    return {
      ...row,
      for (final c in widget.columns)
        if (_fields[c.key]!.text != _initial(c)) c.key: _value(c),
    }..remove('id');
  }

  void _save(WriteRunner run) {
    if (!_form.currentState!.validate()) return;
    final filled = widget.columns.any(
      (c) => c.type != 'date' && _fields[c.key]!.text.trim().isNotEmpty,
    );
    if (!filled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.t('Fill in the entry before saving'))),
      );
      return;
    }
    final repository = ref.read(ledgerRepositoryProvider);
    final data = _data();
    run(
      () => widget.row == null
          ? repository.addEntry(widget.slug, data)
          : repository.updateEntry(widget.slug, widget.row!['id'] as int, data),
      success: 'Entry saved',
      onSuccess: () => Navigator.of(context).pop(),
    );
  }

  Future<void> _pickDate(TextEditingController field) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseApiDate(field.text) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) field.text = formatApiDate(picked);
  }

  Widget _input(LedgerColumn column) {
    final controller = _fields[column.key]!;
    final isDate = column.type == 'date';
    final isNumber = column.type == 'number';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        readOnly: isDate,
        onTap: isDate ? () => _pickDate(controller) : null,
        keyboardType: isNumber
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : null,
        decoration: InputDecoration(
          labelText: context.t(column.label),
          suffixIcon: isDate ? const Icon(Icons.calendar_today) : null,
        ),
        validator: (value) {
          final text = value!.trim();
          final changed = value != _initial(column);
          return isNumber &&
                  changed &&
                  hasValue(text) &&
                  num.tryParse(text) == null
              ? context.t('Enter a number')
              : null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t(widget.row == null ? 'Add entry' : 'Edit entry')),
      ),
      body: Form(
        key: _form,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final column in widget.columns) _input(column),
              WriteBuilder(
                builder: (context, run) => FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 48),
                  ),
                  onPressed: run == null ? null : () => _save(run),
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
