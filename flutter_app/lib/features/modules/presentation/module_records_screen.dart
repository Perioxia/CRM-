import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/settings.dart';
import 'package:perioxia_crm/data/repositories/module_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/modules/providers/module_providers.dart';
import 'package:perioxia_crm/features/settings/presentation/settings_widgets.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

class ModuleRecordsScreen extends ConsumerWidget {
  const ModuleRecordsScreen({super.key, required this.slug});

  final String slug;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = moduleRecordsProvider(slug);
    final name = ref
        .watch(provider)
        .when(
          data: (data) => data.module.name,
          loading: () => slug,
          error: (_, _) => slug,
        );
    return LoadedScreen<ModuleRecords>(
      title: name,
      provider: provider,
      children: (context, data) => [
        SectionTitle(context.t('New record')),
        _NewRecord(
          key: ValueKey('new-record-${data.module.id}'),
          slug: slug,
          moduleId: data.module.id,
          fields: data.fields,
        ),
        SectionTitle(context.t('Records')),
        if (data.records.isEmpty) Muted(context.t('No records yet.')),
        for (final record in data.records)
          _Record(
            key: ValueKey(record.id),
            slug: slug,
            data: data,
            record: record,
          ),
      ],
    );
  }
}

class _NewRecord extends ConsumerStatefulWidget {
  const _NewRecord({
    super.key,
    required this.slug,
    required this.moduleId,
    required this.fields,
  });

  final String slug;
  final int moduleId;
  final List<FieldDef> fields;

  @override
  ConsumerState<_NewRecord> createState() => _NewRecordState();
}

class _NewRecordState extends ConsumerState<_NewRecord> {
  final _title = TextEditingController();
  final _text = <String, TextEditingController>{};
  final _chosen = <String, String>{};

  TextEditingController _controller(String key) =>
      _text.putIfAbsent(key, TextEditingController.new);

  @override
  void dispose() {
    _title.dispose();
    for (final controller in _text.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> _values() => {
    for (final field in widget.fields)
      if ((_chosen[field.key] ?? _text[field.key]?.text.trim() ?? '')
          case final value when value.isNotEmpty)
        field.key: value,
  };

  void _clear() => setState(() {
    _title.clear();
    for (final controller in _text.values) {
      controller.clear();
    }
    _chosen.clear();
  });

  Future<void> _pickDate(String key) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseApiDate(_chosen[key]) ?? DateTime.now(),
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (picked != null && mounted) {
      setState(() => _chosen[key] = formatApiDate(picked));
    }
  }

  Widget _input(FieldDef field) {
    final chosen = _chosen[field.key];
    return switch (field.type) {
      'picklist' => Picker<String>(
        label: field.name,
        value: chosen ?? '',
        translate: false,
        options: {
          '': '—',
          for (final option in field.options ?? const <String>[])
            option: option,
        },
        onChanged: (value) => setState(() => _chosen[field.key] = value),
      ),
      'date' => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(field.name),
        subtitle: Text(chosen == null ? '—' : formatDate(chosen)),
        trailing: chosen == null
            ? const Icon(Icons.date_range)
            : IconButton(
                tooltip: context.t('Clear date'),
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _chosen.remove(field.key)),
              ),
        onTap: () => _pickDate(field.key),
      ),
      _ => TextField(
        controller: _controller(field.key),
        keyboardType: field.type == 'number'
            ? const TextInputType.numberWithOptions(decimal: true, signed: true)
            : null,
        decoration: InputDecoration(labelText: field.name),
      ),
    };
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _title,
        maxLength: 200,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(labelText: context.t('Title')),
      ),
      for (final field in widget.fields)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _input(field),
        ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: tallButton,
          onPressed: run == null || _title.text.trim().isEmpty
              ? null
              : () => run(
                  () => ref
                      .read(moduleRepositoryProvider)
                      .addRecord(
                        widget.moduleId,
                        _title.text.trim(),
                        _values(),
                      ),
                  success: 'Record created',
                  onSuccess: () {
                    _clear();
                    ref.invalidate(moduleRecordsProvider(widget.slug));
                  },
                ),
          child: Text(context.t('Add')),
        ),
      ),
    ],
  );
}

class _Record extends ConsumerWidget {
  const _Record({
    super.key,
    required this.slug,
    required this.data,
    required this.record,
  });

  final String slug;
  final ModuleRecords data;
  final ModuleRecord record;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AdminCard(
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              for (final field in data.fields)
                Muted(
                  '${field.name}: ${field.type == 'date' && record.values[field.key] != null ? formatDate(record.values[field.key]) : record.values[field.key] ?? '—'}',
                ),
            ],
          ),
        ),
        WriteBuilder(
          builder: (context, run) => IconButton(
            tooltip: context.t('Delete {name}', {'name': record.title}),
            icon: Icon(Icons.delete_outline, color: context.desk.error),
            onPressed: run == null
                ? null
                : () async {
                    final ok = await confirmAction(
                      context,
                      title: context.t('Delete record?'),
                      message: context.t(
                        '{name} is deleted. This cannot be undone.',
                        {'name': record.title},
                      ),
                      confirm: context.t('Delete'),
                      destructive: true,
                    );
                    if (!ok || !context.mounted) return;
                    await run(
                      () => ref
                          .read(moduleRepositoryProvider)
                          .deleteRecord(data.module.id, record.id),
                      success: 'Record deleted',
                      onSuccess: () =>
                          ref.invalidate(moduleRecordsProvider(slug)),
                    );
                  },
          ),
        ),
      ],
    ),
  );
}
