import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

class StatusBadge extends StatelessWidget {
  final String label;
  final Color? color;

  const StatusBadge({super.key, required this.label, this.color});

  Color _color(BuildContext context) {
    if (color != null) return color!;
    switch (label.toLowerCase()) {
      case 'new':
        return context.desk.info;
      case 'active':
      case 'contacted':
        return context.desk.accent;
      case 'converted':
      case 'completed':
      case 'approved':
        return context.desk.success;
      case 'lost':
      case 'rejected':
        return context.desk.error;
      case 'pending':
        return context.desk.warning;
      default:
        return context.desk.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tone = _color(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        context.t(label),
        style: TextStyle(
          color: tone,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
