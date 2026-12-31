import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

/// Widgets used by the manager, MD, admin, platform and leave screens.

/// Asks before a write. [title], [message] and [confirm] arrive translated, and
/// the message names who or what is affected.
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
      scrollable: true,
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: Text(dialog.t('Cancel')),
        ),
        FilledButton(
          style: destructive
              ? FilledButton.styleFrom(
                  backgroundColor: dialog.desk.error,
                  foregroundColor: dialog.desk.textInverse,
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

/// [confirmAction] with an optional text. Null means cancelled.
Future<String?> askWithNote(
  BuildContext context, {
  required String title,
  required String message,
  required String confirm,
  required String hint,
  bool destructive = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NoteDialog(
    title: title,
    message: message,
    confirm: confirm,
    hint: hint,
    destructive: destructive,
  ),
);

class _NoteDialog extends StatefulWidget {
  const _NoteDialog({
    required this.title,
    required this.message,
    required this.confirm,
    required this.hint,
    required this.destructive,
  });

  final String title;
  final String message;
  final String confirm;
  final String hint;
  final bool destructive;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.message),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 2,
            decoration: InputDecoration(labelText: widget.hint),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('Cancel')),
        ),
        FilledButton(
          style: widget.destructive
              ? FilledButton.styleFrom(
                  backgroundColor: context.desk.error,
                  foregroundColor: context.desk.textInverse,
                )
              : null,
          onPressed: () => Navigator.pop(context, _note.text.trim()),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// A snack bar for a sentence the caller has already worded.
void showNote(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Card surface; tappable when [onTap] is given.
class AdminCard extends StatelessWidget {
  const AdminCard({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  /// Already translated.
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// Secondary text under a card title.
class Muted extends StatelessWidget {
  const Muted(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
  );
}

/// Label on the left, value on the right; both wrap.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});

  /// Already translated.
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(color: context.desk.textSecondary),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

/// Figure tiles, two to a row on a phone. Labels arrive translated.
class StatGrid extends StatelessWidget {
  const StatGrid(this.stats, {super.key, this.onTap});

  final List<(String label, String value)> stats;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 600 ? 4 : 2;
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (index, (label, value)) in stats.indexed)
            SizedBox(
              width: width,
              child: Material(
                color: context.desk.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: context.desk.border),
                ),
                child: InkWell(
                  onTap: onTap == null ? null : () => onTap!(index),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Muted(label),
                        const SizedBox(height: 4),
                        Text(
                          value,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// Initial for an avatar; the name may be empty.
String initialOf(String name) =>
    name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();

/// English label of a role code, to pass through `context.t`.
String roleLabel(String role) => switch (role.toLowerCase()) {
  'sales' => 'Sales',
  'manager' => 'Manager',
  'md' => 'Managing Director',
  'purchase' => 'Purchase',
  'admin' => 'Admin',
  _ => role,
};

const tenantRoles = ['sales', 'manager', 'md', 'purchase', 'admin'];

/// English label of a lower-case status word, to pass through `context.t`.
String statusLabel(String status) => status.isEmpty
    ? status
    : '${status[0].toUpperCase()}${status.substring(1)}';

/// Some endpoints send money as text with Western grouping (`₹1,234,567`);
/// this regroups it the Indian way and leaves any other text alone.
String rupeeText(String value) {
  if (!value.startsWith('₹')) return value;
  final amount = num.tryParse(value.substring(1).replaceAll(',', ''));
  return amount == null ? value : formatInr(amount);
}
