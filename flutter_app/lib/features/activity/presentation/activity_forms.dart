import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/repositories/activity_repository.dart';
import 'package:perioxia_crm/features/activity/presentation/email_compose.dart';
import 'package:perioxia_crm/features/activity/providers/activity_providers.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

String? _filled(TextEditingController field) =>
    field.text.trim().isEmpty ? null : field.text.trim();

class LogCallSheet extends ConsumerStatefulWidget {
  const LogCallSheet({super.key, required this.parent});

  final ActivityParent parent;

  @override
  ConsumerState<LogCallSheet> createState() => _LogCallSheetState();
}

class _LogCallSheetState extends ConsumerState<LogCallSheet> {
  final _duration = TextEditingController();
  final _outcome = TextEditingController();
  final _notes = TextEditingController();
  String _direction = 'outbound';

  @override
  void dispose() {
    _duration.dispose();
    _outcome.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final typed = _filled(_duration);
    final seconds = typed == null ? null : int.tryParse(typed);
    if (typed != null && (seconds == null || seconds < 0)) {
      throw const ApiException(message: 'Enter the duration in whole seconds');
    }
    await ref
        .read(activityRepositoryProvider)
        .logCall(
          widget.parent,
          direction: _direction,
          durationSeconds: seconds,
          outcome: _filled(_outcome),
          notes: _filled(_notes),
        );
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Log call',
    children: [
      DropdownButtonFormField<String>(
        initialValue: _direction,
        isExpanded: true,
        decoration: InputDecoration(labelText: context.t('Direction')),
        items: [
          DropdownMenuItem(
            value: 'outbound',
            child: Text(context.t('Outbound')),
          ),
          DropdownMenuItem(value: 'inbound', child: Text(context.t('Inbound'))),
        ],
        onChanged: (value) => _direction = value ?? 'outbound',
      ),
      TextField(
        controller: _duration,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(labelText: context.t('Duration (seconds)')),
      ),
      TextField(
        controller: _outcome,
        maxLength: 255,
        decoration: InputDecoration(labelText: context.t('Outcome')),
      ),
      TextField(
        controller: _notes,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: context.t('Notes')),
      ),
      WriteButton(
        label: 'Log call',
        success: 'Call logged',
        write: _save,
        onSuccess: () {
          ref.read(activityRevisionProvider.notifier).bump();
          Navigator.pop(context);
        },
      ),
    ],
  );
}

class ScheduleMeetingSheet extends ConsumerStatefulWidget {
  const ScheduleMeetingSheet({super.key, required this.parent});

  final ActivityParent parent;

  @override
  ConsumerState<ScheduleMeetingSheet> createState() =>
      _ScheduleMeetingSheetState();
}

class _ScheduleMeetingSheetState extends ConsumerState<ScheduleMeetingSheet> {
  final _subject = TextEditingController();
  final _location = TextEditingController();
  late DateTime _day = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _subject.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final subject = _filled(_subject);
    if (subject == null) {
      throw const ApiException(message: 'Enter a subject');
    }
    await ref
        .read(activityRepositoryProvider)
        .scheduleMeeting(
          widget.parent,
          subject: subject,
          startsAt: DateTime(
            _day.year,
            _day.month,
            _day.day,
            _time.hour,
            _time.minute,
          ),
          location: _filled(_location),
        );
  }

  @override
  Widget build(BuildContext context) => SheetFrame(
    title: 'Schedule meeting',
    children: [
      const ConnectionNote(calendar: true),
      TextField(
        controller: _subject,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(labelText: context.t('Subject')),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _day,
            firstDate: DateTime.now().subtract(const Duration(days: 365)),
            lastDate: DateTime.now().add(const Duration(days: 730)),
          );
          if (picked != null && mounted) setState(() => _day = picked);
        },
        icon: const Icon(Icons.calendar_today),
        label: Text(formatDate(_day)),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: _time,
          );
          if (picked != null && mounted) setState(() => _time = picked);
        },
        icon: const Icon(Icons.schedule),
        label: Text(_time.format(context)),
      ),
      TextField(
        controller: _location,
        decoration: InputDecoration(labelText: context.t('Location')),
      ),
      WriteButton(
        label: 'Schedule meeting',
        success: 'Meeting scheduled',
        write: _save,
        onSuccess: () {
          ref.read(activityRevisionProvider.notifier).bump();
          Navigator.pop(context);
        },
      ),
    ],
  );
}
