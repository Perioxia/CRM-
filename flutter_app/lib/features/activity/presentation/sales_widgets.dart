import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// A converted lead reads as "Client", as on the web.
class LeadStatusBadge extends StatelessWidget {
  const LeadStatusBadge(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) => StatusBadge(
    label: status == 'Converted' ? 'Client' : status,
    color: switch (status) {
      'Converted' => context.desk.success,
      'Lost' => context.desk.textMuted,
      _ => context.desk.info,
    },
  );
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.action,
  });

  /// English source string; translated here.
  final String title;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t(title),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
}

/// A section that loads its content only once opened.
class ExpandCard extends StatelessWidget {
  const ExpandCard({super.key, required this.title, required this.child});

  /// English source string; translated here.
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      title: Text(
        context.t(title),
        style: Theme.of(context).textTheme.titleSmall,
      ),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      children: [child],
    ),
  );
}

class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;

  /// English source string; translated here.
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: context.desk.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t(label),
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: context.desk.textSecondary),
              ),
              Text(value == null || value!.isEmpty ? '—' : value!),
            ],
          ),
        ),
      ],
    ),
  );
}

class MutedText extends StatelessWidget {
  const MutedText(this.text, {super.key, this.color});

  /// Already translated.
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: color ?? context.desk.textSecondary),
  );
}

/// How many records the list holds in all, once the server has said.
class ListTotal extends StatelessWidget {
  const ListTotal({super.key, required this.list, required this.label});

  final PagedListController<Object?> list;

  /// English source string.
  final String label;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: list,
    builder: (context, _) => list.total == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: MutedText('${list.total} ${context.t(label)}'),
            ),
          ),
  );
}

/// A tappable list row.
class RecordCard extends StatelessWidget {
  const RecordCard({super.key, this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    ),
  );
}

/// One row of chips that scrolls sideways instead of wrapping or overflowing.
class ChipBar<T> extends StatelessWidget {
  const ChipBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  /// Value and English label.
  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(
      children: [
        for (final (value, label) in options)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(context.t(label)),
              selected: value == selected,
              onSelected: (_) => onSelected(value),
            ),
          ),
      ],
    ),
  );
}

/// Asks before a change that is hard to undo.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  bool destructive = false,
}) async {
  final answer = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(message)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(context.t('Cancel')),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: context.desk.error,
                  foregroundColor: context.desk.textInverse,
                )
              : null,
          onPressed: () => Navigator.pop(dialog, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return answer ?? false;
}
