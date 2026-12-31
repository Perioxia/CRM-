import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/repositories/meeting_repository.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

final _leadChoicesProvider = FutureProvider.autoDispose
    .family<List<LeadChoice>, String>((ref, query) async {
      final repository = ref.watch(meetingRepositoryProvider);
      final id = int.tryParse(query);
      if (id != null && id > 0) return [(id: id, name: '#$id')];
      return repository.searchLeads(query);
    });

/// Pops true once the appointment is saved.
class NewAppointmentScreen extends ConsumerStatefulWidget {
  const NewAppointmentScreen({super.key});

  @override
  ConsumerState<NewAppointmentScreen> createState() =>
      _NewAppointmentScreenState();
}

class _NewAppointmentScreenState extends ConsumerState<NewAppointmentScreen> {
  final _subject = TextEditingController();
  final _location = TextEditingController();
  DateTime _when = DateTime.now().add(const Duration(hours: 1));
  LeadChoice? _lead;
  String _query = '';

  @override
  void dispose() {
    _subject.dispose();
    _location.dispose();
    super.dispose();
  }

  bool get _complete => _subject.text.trim().isNotEmpty && _lead != null;

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 2),
      initialDate: _when,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (time == null || !mounted) return;
    setState(() {
      _when = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _save() {
    final location = _location.text.trim();
    return ref
        .read(meetingRepositoryProvider)
        .create(
          subject: _subject.text.trim(),
          startsAt: _when.toUtc().toIso8601String(),
          leadId: _lead!.id,
          location: location.isEmpty ? null : location,
        );
  }

  @override
  Widget build(BuildContext context) {
    final lead = _lead;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('New Appointment'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _subject,
            maxLength: 255,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: context.t('Subject')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _pickTime,
            icon: const Icon(Icons.schedule),
            label: Text(
              '${context.t('Starts at')}: ${formatDateTime(_when)}',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 16),
          if (lead != null)
            InputChip(
              label: Text(lead.name),
              onDeleted: () => setState(() => _lead = null),
              deleteButtonTooltipMessage: context.t('Remove'),
            )
          else ...[
            SearchField(
              hint: 'Search or lead id',
              initialValue: _query,
              onChanged: (query) => setState(() => _query = query),
            ),
            if (_query.length >= 2 || int.tryParse(_query) != null) _choices(),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _location,
            maxLength: 255,
            decoration: InputDecoration(labelText: context.t('Location')),
          ),
          const SizedBox(height: 8),
          if (!_complete)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                context.t('A subject and a lead are needed.'),
                style: TextStyle(fontSize: 12, color: context.desk.textMuted),
              ),
            ),
          if (_complete)
            WriteButton(
              label: 'Save',
              success: 'Appointment created.',
              write: _save,
              onSuccess: () => Navigator.pop(context, true),
            )
          else
            FilledButton(onPressed: null, child: Text(context.t('Save'))),
        ],
      ),
    );
  }

  Widget _choices() {
    final results = _leadChoicesProvider(_query);
    return SizedBox(
      height: 220,
      child: AsyncView<List<LeadChoice>>(
        value: ref.watch(results),
        onRetry: () => ref.invalidate(results),
        isEmpty: (list) => list.isEmpty,
        emptyTitle: 'No leads found',
        emptyIcon: Icons.person_search_outlined,
        data: (leads) => ListView(
          children: [
            for (final choice in leads)
              ListTile(
                title: Text(choice.name),
                subtitle: Text('#${choice.id}'),
                onTap: () => setState(() => _lead = choice),
              ),
          ],
        ),
      ),
    );
  }
}
