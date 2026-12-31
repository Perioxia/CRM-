import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/ledger_repository.dart';
import 'package:perioxia_crm/features/finance/presentation/ledger_entry_form.dart';
import 'package:perioxia_crm/features/finance/presentation/ledger_values.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';
import 'package:perioxia_crm/features/invoices/presentation/share_link_controls.dart';
import 'package:perioxia_crm/features/invoices/share.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// Web routes use kebab-case; the API expects snake_case slugs.
String normalizeLedgerSlug(String slug) => slug.replaceAll('-', '_');

final _ledgerProvider = FutureProvider.autoDispose.family<Ledger, String>(
  (ref, slug) => ref.watch(ledgerRepositoryProvider).ledger(slug),
);

class LedgerDetailScreen extends ConsumerStatefulWidget {
  const LedgerDetailScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<LedgerDetailScreen> createState() => _LedgerDetailScreenState();
}

class _LedgerDetailScreenState extends ConsumerState<LedgerDetailScreen> {
  String _search = '';
  String? _date;
  final _deleting = <int>{};

  late final String _slug = normalizeLedgerSlug(widget.slug);

  String? _dateKey(Ledger ledger) =>
      ledger.columns.where((c) => c.type == 'date').firstOrNull?.key;

  /// Matching rows, newest first.
  List<Map<String, dynamic>> _rows(Ledger ledger) {
    final dateKey = _dateKey(ledger);
    final needle = _search.toLowerCase();
    final rows = ledger.rows.where((row) {
      if (_date != null && !'${row[dateKey] ?? ''}'.startsWith(_date!)) {
        return false;
      }
      return needle.isEmpty ||
          ledger.columns.any(
            (c) => '${row[c.key] ?? ''}'.toLowerCase().contains(needle),
          );
    }).toList();
    if (dateKey != null) {
      rows.sort(
        (a, b) => '${b[dateKey] ?? ''}'.compareTo('${a[dateKey] ?? ''}'),
      );
    }
    return rows;
  }

  Future<void> _edit(Ledger ledger, [Map<String, dynamic>? row]) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            LedgerEntryForm(slug: _slug, columns: ledger.columns, row: row),
      ),
    );
    if (mounted) ref.invalidate(_ledgerProvider(_slug));
  }

  Future<void> _delete(Ledger ledger, Map<String, dynamic> row) async {
    final id = row['id'] as int;
    // The first columns say which entry it is; the amount is always named.
    final filled = ledger.columns.where((c) => hasValue(row[c.key])).toList();
    final summary = {
      ...filled.take(3),
      ...filled.where((c) => c.key == 'amount'),
    }.map((c) => ledgerCell(c, row[c.key])).join(' · ');
    final confirmed = await confirmAction(
      context,
      title: 'Delete entry?',
      message: context.t('{entry}. This cannot be undone.', {'entry': summary}),
      action: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    setState(() => _deleting.add(id));
    await runWrite(
      context,
      () => ref.read(ledgerRepositoryProvider).deleteEntry(_slug, id),
      success: 'Entry deleted',
    );
    if (!mounted) return;
    setState(() => _deleting.remove(id));
    ref.invalidate(_ledgerProvider(_slug));
  }

  /// The web's Export button, as a file handed to the share sheet.
  Future<void> _export(Ledger ledger) {
    final sharer = ref.read(sharerProvider);
    final origin = shareOrigin(context);
    // The byte order mark tells Excel the file is UTF-8.
    final csv = '\uFEFF${ledgerCsv(ledger.columns, _rows(ledger))}';
    return runWrite(
      context,
      () => sharer.file(utf8.encode(csv), '$_slug.csv', 'text/csv', origin),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseApiDate(_date) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _date = formatApiDate(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = _ledgerProvider(_slug);
    final ledger = ref.watch(provider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          context.t(
            ledger.when(
              data: (d) => d.name,
              loading: () => 'Ledger',
              error: (_, _) => 'Ledger',
            ),
          ),
        ),
        actions: [
          ?ledger.whenOrNull(
            data: (data) => IconButton(
              tooltip: context.t('Export'),
              icon: const Icon(Icons.file_download_outlined),
              onPressed: () => _export(data),
            ),
          ),
        ],
      ),
      floatingActionButton: ledger.when(
        loading: () => null,
        error: (_, _) => null,
        data: (data) => data.canEdit
            ? FloatingActionButton.extended(
                onPressed: () => _edit(data),
                icon: const Icon(Icons.add),
                label: Text(context.t('Add entry')),
              )
            : null,
      ),
      body: AsyncView<Ledger>(
        value: ledger,
        onRetry: () => ref.invalidate(provider),
        data: (data) => _body(data, ledger.isLoading),
      ),
    );
  }

  Widget _body(Ledger ledger, bool reloading) {
    final rows = _rows(ledger);
    return RefreshIndicator(
      onRefresh: () =>
          settleRefresh(ref.refresh(_ledgerProvider(_slug).future)),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        itemCount: rows.length + 1,
        itemBuilder: (context, index) => index == 0
            ? _filters(ledger, rows.length)
            : _entry(ledger, rows[index - 1], reloading),
      ),
    );
  }

  Widget _filters(Ledger ledger, int count) {
    return Column(
      key: const ValueKey('filters'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!ledger.canEdit)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: context.desk.textSecondary,
                ),
                const SizedBox(width: 6),
                Text(context.t('View only')),
              ],
            ),
          ),
        SearchField(
          initialValue: _search,
          onChanged: (value) => setState(() => _search = value),
        ),
        if (_dateKey(ledger) != null)
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today, size: 18),
                label: Text(
                  _date == null
                      ? context.t('Filter by date')
                      : formatDate(_date),
                ),
              ),
              if (_date != null)
                IconButton(
                  tooltip: context.t('Clear date filter'),
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _date = null),
                ),
            ],
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            count == 0
                ? context.t('No records found in this ledger.')
                : context.t('{count} records', {'count': count}),
            style: TextStyle(color: context.desk.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _entry(Ledger ledger, Map<String, dynamic> row, bool reloading) {
    final id = row['id'] as int;
    // Negative ids are stock items listed for reference, not stored entries.
    final stored = id > 0;
    final busy = reloading || _deleting.contains(id);
    return SectionCard(
      key: ValueKey(id),
      children: [
        for (final column in ledger.columns)
          if (hasValue(row[column.key]))
            InfoRow(column.label, ledgerCell(column, row[column.key])),
        if (ledger.canEdit && stored)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                tooltip: context.t('Edit entry'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: busy ? null : () => _edit(ledger, row),
              ),
              IconButton(
                tooltip: context.t('Delete entry'),
                icon: Icon(Icons.delete_outline, color: context.desk.error),
                onPressed: busy ? null : () => _delete(ledger, row),
              ),
            ],
          ),
      ],
    );
  }
}
