import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/import_repository.dart';
import 'package:perioxia_crm/features/documents/files.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _maxImportBytes = 2 * 1024 * 1024;

enum ImportKind {
  leads(
    entityType: 'lead',
    title: 'Import leads from CSV or Excel',
    extensions: ['csv', 'xlsx'],
    pick: 'Choose CSV or Excel (.xlsx) file',
    fields: {
      'name': 'Name (required)',
      'email': 'Email (optional)',
      'phone': 'Phone (optional)',
      'company': 'Company (optional)',
      'source': 'Source (optional)',
      'service_type': 'Service type (optional)',
      'website': 'Website (optional)',
      'industry': 'Industry (optional)',
      'linkedin_url': 'LinkedIn (optional)',
      'notes': 'Notes (optional)',
    },
  ),
  clients(
    entityType: 'client',
    title: 'Import clients from CSV',
    extensions: ['csv'],
    pick: 'Choose CSV file',
    fields: {
      'name': 'Name',
      'email': 'Email',
      'phone': 'Phone',
      'company': 'Company',
      'address': 'Address',
      'gstin': 'GSTIN',
    },
  ),
  deals(
    entityType: 'deal',
    title: 'Import deals from CSV',
    extensions: ['csv'],
    pick: 'Choose CSV file',
    fields: {
      'title': 'Title',
      'amount': 'Amount',
      'client_email': 'Client email',
      'client_name': 'Client name',
      'expected_close': 'Expected close',
      'source': 'Source',
    },
  );

  const ImportKind({
    required this.entityType,
    required this.title,
    required this.extensions,
    required this.pick,
    required this.fields,
  });

  final String entityType;
  final String title;
  final List<String> extensions;
  final String pick;

  /// Field name to its English label.
  final Map<String, String> fields;
}

/// Choose a file, check the column mapping, then import the new rows. Pops true
/// once rows were created.
class CsvImportScreen extends ConsumerStatefulWidget {
  const CsvImportScreen({super.key, required this.kind});

  final ImportKind kind;

  static Future<bool> open(BuildContext context, ImportKind kind) async =>
      await Navigator.of(context, rootNavigator: true).push<bool>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => CsvImportScreen(kind: kind),
        ),
      ) ??
      false;

  @override
  ConsumerState<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends ConsumerState<CsvImportScreen> {
  String? _name;
  Uint8List? _bytes;
  ImportPreview? _preview;
  Map<String, String> _mapping = {};
  Set<String> _extra = {};
  String? _problem;
  bool _loading = false;

  /// Only the newest preview is shown.
  int _request = 0;

  Map<String, Object> get _sent => {
    ..._mapping,
    if (_extra.isNotEmpty) 'notes_extra': _extra.toList(),
  };

  void _reset() => setState(() {
    _request++;
    _name = null;
    _bytes = null;
    _preview = null;
    _mapping = {};
    _extra = {};
    _problem = null;
    _loading = false;
  });

  Future<void> _choose() async {
    final file = await ref.read(uploadPickerProvider)(widget.kind.extensions);
    if (file == null || !mounted) return;
    final extension = file.name.split('.').last.toLowerCase();
    if (!widget.kind.extensions.contains(extension)) {
      throw const ApiException(message: 'This file type is not supported.');
    }
    if (file.size > _maxImportBytes) {
      throw const ApiException(
        message: 'File too large. Maximum size is 2 MB.',
      );
    }
    final bytes = await file.read();
    if (!mounted) return;
    _reset();
    setState(() {
      _name = file.name;
      _bytes = bytes;
    });
    await _load(null);
  }

  Future<void> _load(Map<String, Object>? mapping) async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _problem = null;
    });
    try {
      final preview = await ref
          .read(importRepositoryProvider)
          .preview(widget.kind.name, _name!, _bytes!, mapping: mapping);
      if (!mounted || request != _request) return;
      setState(() {
        _preview = preview;
        if (mapping == null) _mapping = {...preview.suggested};
        _loading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _problem = errorMessage(error);
        _loading = false;
      });
    }
  }

  void _map(String field, String column) {
    setState(() {
      if (column.isEmpty) {
        _mapping.remove(field);
      } else {
        _mapping[field] = column;
        _extra.remove(column);
      }
    });
    _load(_sent);
  }

  Future<void> _commit() async {
    final created = await ref
        .read(importRepositoryProvider)
        .commit(widget.kind.name, _name!, _bytes!, _sent);
    if (!mounted) return;
    ref.invalidate(lastImportProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.t('Imported {count} rows.', {'count': created})),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dataScopeProvider, (_, _) => _reset());
    final preview = _preview;
    return Scaffold(
      appBar: AppBar(title: Text(context.t(widget.kind.title))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          WriteBuilder(
            builder: (context, run) => OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(64, 56)),
              onPressed: run == null ? null : () => run(_choose),
              icon: const Icon(Icons.upload_file_outlined),
              label: Text(
                _name ?? context.t(widget.kind.pick),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          if (_loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_problem != null) ...[
            const SizedBox(height: 12),
            Text(
              context.t(_problem!),
              style: TextStyle(color: context.desk.error),
            ),
            if (_bytes != null)
              TextButton(
                onPressed: () => _load(preview == null ? null : _sent),
                child: Text(context.t('Retry')),
              ),
          ],
          if (preview != null) ..._review(context, preview),
        ],
      ),
    );
  }

  List<Widget> _review(BuildContext context, ImportPreview preview) {
    final used = _mapping.values.toSet();
    final spare = [
      for (final header in preview.headers)
        if (header.isNotEmpty && !used.contains(header)) header,
    ];
    return [
      const SizedBox(height: 16),
      for (final field in widget.kind.fields.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DropdownButtonFormField<String>(
            key: ValueKey((_name, field.key, _mapping[field.key])),
            initialValue: preview.headers.contains(_mapping[field.key])
                ? _mapping[field.key]
                : '',
            isExpanded: true,
            decoration: InputDecoration(labelText: context.t(field.value)),
            items: [
              DropdownMenuItem(value: '', child: Text(context.t('— skip —'))),
              for (final header in preview.headers.toSet())
                if (header.isNotEmpty)
                  DropdownMenuItem(
                    value: header,
                    child: Text(header, overflow: TextOverflow.ellipsis),
                  ),
            ],
            onChanged: (value) => _map(field.key, value ?? ''),
          ),
        ),
      if (widget.kind == ImportKind.leads && spare.isNotEmpty) ...[
        Text(context.t('Extra CSV columns → append to notes (optional)')),
        for (final column in spare)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(column),
            value: _extra.contains(column),
            onChanged: (checked) {
              setState(() {
                checked! ? _extra.add(column) : _extra.remove(column);
              });
              _load(_sent);
            },
          ),
      ],
      const SizedBox(height: 8),
      Text(
        context.t('{new} new · {duplicate} duplicate · {invalid} invalid', {
          'new': preview.newCount,
          'duplicate': preview.duplicateCount,
          'invalid': preview.invalidCount,
        }),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      if (widget.kind == ImportKind.leads)
        Text(
          context.t(
            'Importing this file again adds only new rows. A row is a duplicate when its email or phone already belongs to a lead.',
          ),
          style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
        ),
      const SizedBox(height: 8),
      for (final row in preview.rows.take(20))
        Card(
          margin: const EdgeInsets.only(bottom: 6),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [context.t(row.status), ?row.reason].join(' · '),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: switch (row.status) {
                      'new' => context.desk.success,
                      'invalid' => context.desk.error,
                      _ => context.desk.warning,
                    },
                  ),
                ),
                for (final value in row.values.entries)
                  Text(
                    '${value.key}: ${value.value}',
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 8),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(64, 48)),
          onPressed: run == null || _loading || preview.newCount == 0
              ? null
              : () => run(_commit),
          child: Text(
            context.t('Import {count} new', {'count': preview.newCount}),
          ),
        ),
      ),
    ];
  }
}
