import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/features/public/open_page_button.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/error_banner.dart';
import 'package:share_plus/share_plus.dart';

/// A screen over one load: loading, error with retry, pull to refresh.
class LoadedScreen<T> extends ConsumerWidget {
  const LoadedScreen({
    super.key,
    required this.title,
    required this.provider,
    required this.children,
  });

  /// English source string; translated here.
  final String title;
  final FutureProvider<T> provider;
  final List<Widget> Function(BuildContext context, T data) children;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: Text(context.t(title))),
    body: AsyncView<T>(
      value: ref.watch(provider),
      onRetry: () => ref.invalidate(provider),
      data: (data) => RefreshIndicator(
        onRefresh: () => ref.refresh(provider.future),
        child: FormList(children: children(context, data)),
      ),
    ),
  );
}

/// [AsyncView] for a section inside a scrolling page.
class InlineView<T> extends StatelessWidget {
  const InlineView({
    super.key,
    required this.value,
    required this.onRetry,
    required this.data,
  });

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context) {
    const loading = Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: CircularProgressIndicator()),
    );
    if (value.isLoading && value.hasError && !value.hasValue) return loading;
    return value.when(
      loading: () => loading,
      error: (error, _) => ErrorBanner(
        message: context.t(errorMessage(error)),
        onRetry: onRetry,
      ),
      data: data,
    );
  }
}

/// A scrolling column that keeps every child built, so a form does not lose
/// what was typed when it scrolls away.
class FormList extends StatelessWidget {
  const FormList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

Future<void> copyText(BuildContext context, String text) async {
  final done = context.t('Copied');
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) showNote(context, done);
}

/// A value with a copy button.
class CopyRow extends StatelessWidget {
  const CopyRow(this.label, this.value, {super.key});

  /// Already translated.
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Muted(label), SelectableText(value)],
          ),
        ),
        OpenPageButton(value),
        IconButton(
          tooltip: context.t('Copy {what}', {'what': label}),
          icon: const Icon(Icons.copy, size: 20),
          onPressed: () => copyText(context, value),
        ),
      ],
    ),
  );
}

/// Shows a secret the server sends once, until the person closes it. Nothing
/// keeps it after that.
Future<void> showSecret(
  BuildContext context, {
  required String title,
  required Map<String, String> values,
  String? note,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (dialog) => AlertDialog(
    scrollable: true,
    title: Text(title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(dialog.t('It will not be shown again.')),
        const SizedBox(height: 8),
        for (final entry in values.entries) CopyRow(entry.key, entry.value),
        if (note != null) Muted(note),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(dialog),
        child: Text(dialog.t('Done')),
      ),
    ],
  ),
);

/// Hands a text file to the system share sheet. Tests replace it.
final textFileSharerProvider =
    Provider<Future<void> Function(String name, String mime, String text)>(
      (ref) => (name, mime, text) async {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(utf8.encode(text), mimeType: mime)],
            fileNameOverrides: [name],
          ),
        );
      },
    );

/// A dropdown over `value -> English label`.
class Picker<V> extends StatelessWidget {
  const Picker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.translate = true,
  });

  /// English source string; translated here.
  final String label;
  final V value;
  final Map<V, String> options;
  final ValueChanged<V>? onChanged;

  /// False for names typed by people.
  final bool translate;

  @override
  Widget build(BuildContext context) => InputDecorator(
    decoration: InputDecoration(labelText: context.t(label), isDense: true),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<V>(
        value: value,
        isExpanded: true,
        isDense: true,
        items: [
          for (final option in options.entries)
            DropdownMenuItem<V>(
              value: option.key,
              child: Text(
                translate ? context.t(option.value) : option.value,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged == null ? null : (value) => onChanged!(value as V),
      ),
    ),
  );
}

/// Full-width button with a 48dp target.
ButtonStyle get tallButton =>
    FilledButton.styleFrom(minimumSize: const Size(64, 48));
