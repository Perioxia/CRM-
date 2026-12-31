import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/record_tools_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/sales_widgets.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// The company's own fields of a lead, deal or client. Absent when it has none.
class CustomValuesSection extends ConsumerWidget {
  const CustomValuesSection({
    super.key,
    required this.entity,
    required this.values,
    required this.canEdit,
    required this.save,
  });

  /// `lead`, `deal` or `client`.
  final String entity;

  /// Field key to stored value, as the record was last read.
  final Map<String, String?> values;
  final bool canEdit;

  /// Writes the values and reloads the record.
  final Future<void> Function(BuildContext context, Map<String, String> values)
  save;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = customFieldsProvider(entity);
    return ref
        .watch(provider)
        .when(
          loading: () => const SizedBox.shrink(),
          error: (error, _) => ErrorBanner(
            message: context.t(errorMessage(error)),
            onRetry: () => ref.invalidate(provider),
          ),
          data: (all) {
            final fields = [
              for (final field in all)
                if (field.isActive) field,
            ];
            if (fields.isEmpty) return const SizedBox.shrink();
            return SectionCard(
              title: 'Custom fields',
              child: _Fields(
                key: ValueKey(values),
                fields: fields,
                values: values,
                canEdit: canEdit,
                save: save,
              ),
            );
          },
        );
  }
}

class _Fields extends StatefulWidget {
  const _Fields({
    super.key,
    required this.fields,
    required this.values,
    required this.canEdit,
    required this.save,
  });

  final List<CustomFieldDef> fields;
  final Map<String, String?> values;
  final bool canEdit;
  final Future<void> Function(BuildContext context, Map<String, String> values)
  save;

  @override
  State<_Fields> createState() => _FieldsState();
}

class _FieldsState extends State<_Fields> {
  late final _values = <String, String>{
    for (final field in widget.fields)
      field.key: widget.values[field.key] ?? '',
  };

  Widget _field(CustomFieldDef field) {
    final value = _values[field.key]!;
    final decoration = InputDecoration(labelText: field.name);
    if (!widget.canEdit) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [MutedText(field.name), Text(value.isEmpty ? '—' : value)],
        ),
      );
    }
    if (field.type == 'picklist') {
      return DropdownButtonFormField<String>(
        initialValue: field.options.contains(value) ? value : '',
        isExpanded: true,
        decoration: decoration,
        items: [
          DropdownMenuItem(value: '', child: Text(context.t('Select'))),
          for (final option in field.options)
            DropdownMenuItem(value: option, child: Text(option)),
        ],
        onChanged: (picked) => _values[field.key] = picked ?? '',
      );
    }
    if (field.type == 'date') {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: parseApiDate(value) ?? DateTime.now(),
            firstDate: DateTime(1900),
            lastDate: DateTime(2100),
          );
          if (picked != null && mounted) {
            setState(() => _values[field.key] = formatApiDate(picked));
          }
        },
        icon: const Icon(Icons.calendar_today),
        label: Text(
          '${field.name}: ${value.isEmpty ? '—' : formatDate(value)}',
        ),
      );
    }
    return TextFormField(
      initialValue: value,
      keyboardType: field.type == 'number'
          ? const TextInputType.numberWithOptions(decimal: true, signed: true)
          : null,
      decoration: decoration,
      onChanged: (text) => _values[field.key] = text,
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final field in widget.fields)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _field(field),
        ),
      if (widget.canEdit)
        WriteButton(
          label: 'Save fields',
          success: 'Saved',
          write: () => widget.save(context, _values),
        ),
    ],
  );
}
