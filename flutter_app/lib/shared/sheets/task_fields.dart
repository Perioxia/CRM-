import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';

class PriorityField extends StatelessWidget {
  const PriorityField({
    super.key,
    required this.initialValue,
    required this.onChanged,
  });

  final String initialValue;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: initialValue,
    isExpanded: true,
    decoration: InputDecoration(labelText: context.t('Priority')),
    items: [
      for (final (value, label) in const [
        ('low', 'Low'),
        ('medium', 'Medium'),
        ('high', 'High'),
      ])
        DropdownMenuItem(value: value, child: Text(context.t(label))),
    ],
    onChanged: (value) => onChanged(value ?? initialValue),
  );
}

class DueDateField extends StatelessWidget {
  const DueDateField({super.key, required this.value, required this.onChanged});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
    onPressed: () async {
      final now = DateTime.now();
      final picked = await showDatePicker(
        context: context,
        initialDate: value,
        firstDate: DateTime(now.year, now.month, now.day),
        lastDate: now.add(const Duration(days: 730)),
      );
      if (picked != null) onChanged(picked);
    },
    icon: const Icon(Icons.calendar_today),
    label: Text('${context.t('Due date')}: ${formatDate(value)}'),
  );
}
