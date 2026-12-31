import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

/// Asks before a write that moves money or stock. [title] and [action] are
/// English source strings; [message] is already translated.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(context.t(title)),
      content: Text(message),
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
          child: Text(context.t(action)),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// For pull to refresh. A failed reload is already on screen through
/// AsyncView, so here it is only logged.
Future<void> settleRefresh(Future<Object?> reload) => reload.then<void>(
  (_) {},
  onError: (Object error) => debugPrint('Refresh failed: $error'),
);

String formatQuantity(num value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

class InvoiceStatusBadge extends StatelessWidget {
  const InvoiceStatusBadge(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final desk = context.desk;
    return StatusBadge(
      label: status,
      color: switch (status) {
        'Paid' => desk.success,
        'Pending' || 'Pending review' => desk.warning,
        'Approved' => desk.success,
        'Overdue' || 'Rejected' => desk.error,
        'Draft' => desk.info,
        _ => desk.textMuted,
      },
    );
  }
}

/// Horizontally scrolling single-choice filter.
class FilterChips<T> extends StatelessWidget {
  const FilterChips({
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
  Widget build(BuildContext context) {
    return SingleChildScrollView(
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
}

class SectionCard extends StatelessWidget {
  const SectionCard({super.key, this.title, required this.children});

  /// English source string.
  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Text(
                context.t(title!),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
            ],
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Label on the left, value on the right; both wrap. [label] is an English
/// source string, [value] is shown as given.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.strong = false});

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              context.t(label),
              style: TextStyle(color: context.desk.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
                fontSize: strong ? 16 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A list row for an invoice, order or approval.
class InvoiceRowCard extends StatelessWidget {
  const InvoiceRowCard({
    super.key,
    required this.row,
    required this.onTap,
    this.status,
    this.note,
  });

  final InvoiceRow row;
  final VoidCallback onTap;

  /// Replaces the server status in the badge.
  final String? status;

  /// A further line, already translated.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final badge = status ?? row.status;
    final details = [
      ?row.number,
      ?row.person,
      if (row.date != null) formatDate(row.date),
      if (row.dueDate != null)
        context.t('Due {date}', {'date': formatDate(row.dueDate)}),
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                row.client ?? context.t('Unknown client'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (details.isNotEmpty)
                Text(
                  details,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.desk.textSecondary,
                  ),
                ),
              if (note != null)
                Text(
                  note!,
                  style: TextStyle(
                    fontSize: 12,
                    color: context.desk.textSecondary,
                  ),
                ),
              const SizedBox(height: 6),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    formatInr(row.amount),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (badge != null) InvoiceStatusBadge(badge),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Line items followed by the server's subtotal, GST split and total.
class InvoiceAmounts extends StatelessWidget {
  const InvoiceAmounts({
    super.key,
    required this.lines,
    required this.total,
    this.subtotal,
    this.taxRows = const [],
    this.discount,
    this.discountLabel,
  });

  final List<InvoiceLine> lines;
  final num total;
  final num? subtotal;
  final List<(String, num?)> taxRows;
  final num? discount;

  /// Already translated; replaces the plain "Discount".
  final String? discountLabel;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Items',
      children: [
        if (lines.isEmpty) Text(context.t('No line items')),
        for (final line in lines) _Line(line),
        const Divider(),
        if (subtotal != null) InfoRow('Subtotal', formatInr(subtotal)),
        for (final (label, amount) in taxRows)
          InfoRow(label, formatInr(amount)),
        if (discount != null && discount != 0)
          InfoRow(discountLabel ?? 'Discount', formatInr(discount)),
        InfoRow('Total', formatInr(total), strong: true),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.line);

  final InvoiceLine line;

  @override
  Widget build(BuildContext context) {
    final details = [
      line.unitPrice == null
          ? context.t('Qty {count}', {'count': formatQuantity(line.quantity)})
          : '${formatQuantity(line.quantity)} × ${formatInr(line.unitPrice)}',
      if (line.hsn != null && line.hsn!.isNotEmpty) 'HSN ${line.hsn}',
      if (line.taxRate != null) 'GST ${formatQuantity(line.taxRate!)}%',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(line.description ?? '—'),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                details,
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
              Text(
                formatInr(line.total),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One row of headline figures. It scrolls sideways so that it stays one line
/// high above a list.
class StatStrip extends StatelessWidget {
  const StatStrip(this.stats, {super.key});

  /// English label, value as shown, and an optional colour for the value.
  final List<(String, String, Color?)> stats;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          for (final (label, value, color) in stats)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t(label),
                    style: TextStyle(
                      fontSize: 12,
                      color: context.desk.textSecondary,
                    ),
                  ),
                  Text(
                    value,
                    style: TextStyle(fontWeight: FontWeight.w800, color: color),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// How many rows the current filter holds.
class ItemCount extends StatelessWidget {
  const ItemCount(this.controller, {super.key});

  final PagedListController<Object?> controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => switch (controller.total) {
      final total? => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Align(
          alignment: Alignment.centerRight,
          child: Text(
            context.t('{count} items', {'count': total}),
            style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
          ),
        ),
      ),
      null => const SizedBox.shrink(),
    },
  );
}
