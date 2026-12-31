import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/app_theme.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

/// Pushes a full-screen form or picker above the bottom navigation.
Future<T?> openPage<T>(BuildContext context, Widget page) => Navigator.of(
  context,
  rootNavigator: true,
).push<T>(MaterialPageRoute(builder: (_) => page, fullscreenDialog: true));

/// [title], [message] and [action] are English source strings.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
  Map<String, Object?> args = const {},
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(dialog.t(title, args)),
        content: Text(dialog.t(message, args)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(dialog.t('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(dialog.t(action)),
          ),
        ],
      ),
    ) ??
    false;

/// The large figure of a detail screen. The heading font has no rupee sign, so
/// the body font supplies it.
class BigAmount extends StatelessWidget {
  const BigAmount(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
      color: context.desk.accent,
      fontFamilyFallback: const [AppTheme.bodyFont],
    ),
  );
}

/// A small coloured label. [label] is already translated.
class Tag extends StatelessWidget {
  const Tag(this.label, this.color, {super.key});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// Pending or rejected approval of a deal or a quote discount.
class ApprovalTag extends StatelessWidget {
  const ApprovalTag(this.status, {super.key});

  final String? status;

  @override
  Widget build(BuildContext context) => switch (status) {
    'pending' => Tag(context.t('Pending approval'), context.desk.warning),
    'rejected' => Tag(context.t('Approval rejected'), context.desk.error),
    'approved' => Tag(context.t('Approved'), context.desk.success),
    _ => const SizedBox.shrink(),
  };
}

/// A titled card of a detail screen. [title] is an English source string.
class Section extends StatelessWidget {
  const Section({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) ...[
            Text(
              context.t(title!),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
          ],
          ...children,
        ],
      ),
    ),
  );
}

/// A label and its value. [label] is an English source string, [value] is shown
/// as it is.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final weight = bold ? FontWeight.w700 : FontWeight.w400;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              context.t(label),
              style: TextStyle(
                color: context.desk.textSecondary,
                fontWeight: weight,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(fontWeight: weight),
            ),
          ),
        ],
      ),
    );
  }
}

/// A read-only field that opens something on tap and can be cleared.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    this.onTap,
    this.onClear,
    this.icon = Icons.chevron_right,
  });

  /// English source string.
  final String label;
  final String? value;
  final VoidCallback? onTap;
  final VoidCallback? onClear;
  final IconData icon;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(
        labelText: context.t(label),
        enabled: onTap != null,
        suffixIcon: onClear != null && value != null
            ? IconButton(
                tooltip: context.t('Clear'),
                icon: const Icon(Icons.close),
                onPressed: onClear,
              )
            : Icon(icon),
      ),
      child: value == null ? null : Text(value!),
    ),
  );
}

/// A date picked from the calendar, held as `YYYY-MM-DD`.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = true,
  });

  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool clearable;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseApiDate(value) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) onChanged(formatApiDate(picked));
  }

  @override
  Widget build(BuildContext context) => PickerField(
    label: label,
    value: value == null ? null : formatDate(value),
    icon: Icons.calendar_today_outlined,
    onTap: () => _pick(context),
    onClear: clearable ? () => onChanged(null) : null,
  );
}

/// A server amount as it is typed: no grouping, and paise only when there are
/// any.
String plainAmount(num? value) {
  if (value == null) return '';
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}

final _amount = RegExp(r'^\d+(\.\d{1,2})?$');

/// The amount as the server takes it, without grouping commas.
String cleanAmount(String text) => text.replaceAll(',', '').trim();

/// Null for a valid amount, else an English source string. The server stores
/// money with ten digits before the point.
String? amountError(String text) {
  final cleaned = cleanAmount(text);
  if (!_amount.hasMatch(cleaned)) return 'Enter an amount of 0 or more';
  return num.parse(cleaned) > 9999999999.99 ? 'That amount is too large' : null;
}
