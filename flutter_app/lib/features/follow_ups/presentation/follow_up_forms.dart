import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/follow_up.dart';
import 'package:perioxia_crm/data/models/lead.dart';
import 'package:perioxia_crm/data/repositories/follow_up_repository.dart';
import 'package:perioxia_crm/data/repositories/lead_repository.dart';
import 'package:perioxia_crm/features/follow_ups/providers/follow_ups_provider.dart';
import 'package:perioxia_crm/features/leads/providers/leads_provider.dart';
import 'package:perioxia_crm/shared/sheets/sheet_frame.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/search_field.dart';

/// Leads a follow-up can be set on: the ones with an owner that match.
final _leadChoicesProvider = FutureProvider.autoDispose
    .family<({List<Lead> items, int total}), String>(
      (ref, search) => ref
          .watch(leadRepositoryProvider)
          .getLeads(skip: 0, limit: 20, claimed: true, search: search),
    );

String _apiTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

/// The list and the leads' next step both change after a follow-up write.
void _followUpsChanged(ProviderContainer container) {
  container.invalidate(followUpsProvider);
  container.read(leadsRevisionProvider.notifier).bump();
}

class _WhenFields extends StatelessWidget {
  const _WhenFields({
    required this.day,
    required this.time,
    required this.onDay,
    required this.onTime,
  });

  final DateTime day;
  final TimeOfDay time;
  final ValueChanged<DateTime> onDay;
  final ValueChanged<TimeOfDay> onTime;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: () async {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          final picked = await showDatePicker(
            context: context,
            initialDate: day.isBefore(today) ? today : day,
            firstDate: today,
            lastDate: today.add(const Duration(days: 730)),
          );
          if (picked != null) onDay(picked);
        },
        icon: const Icon(Icons.calendar_today),
        label: Text(formatDate(day)),
      ),
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(64, 48)),
        onPressed: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: time,
          );
          if (picked != null) onTime(picked);
        },
        icon: const Icon(Icons.schedule),
        label: Text(time.format(context)),
      ),
    ],
  );
}

class CompleteFollowUpDialog extends ConsumerStatefulWidget {
  const CompleteFollowUpDialog({super.key, required this.item});

  final FollowUp item;

  @override
  ConsumerState<CompleteFollowUpDialog> createState() =>
      _CompleteFollowUpDialogState();
}

class _CompleteFollowUpDialogState
    extends ConsumerState<CompleteFollowUpDialog> {
  final _outcome = TextEditingController();

  @override
  void dispose() {
    _outcome.dispose();
    super.dispose();
  }

  Future<void> _complete() async {
    final outcome = _outcome.text.trim();
    if (outcome.isEmpty) {
      throw const ApiException(message: 'Enter what happened');
    }
    await ref
        .read(followUpRepositoryProvider)
        .complete(widget.item.id, outcome);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Complete Follow-up')),
    content: SingleChildScrollView(
      child: TextField(
        controller: _outcome,
        autofocus: true,
        minLines: 2,
        maxLines: 4,
        decoration: InputDecoration(labelText: context.t('Outcome')),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          onPressed: run == null
              ? null
              : () => run(
                  _complete,
                  success: 'Follow-up completed',
                  onSuccess: () {
                    _followUpsChanged(
                      ProviderScope.containerOf(context, listen: false),
                    );
                    Navigator.pop(context);
                  },
                ),
          child: Text(context.t('Complete')),
        ),
      ),
    ],
  );
}

class RescheduleDialog extends ConsumerStatefulWidget {
  const RescheduleDialog({super.key, required this.item});

  final FollowUp item;

  @override
  ConsumerState<RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends ConsumerState<RescheduleDialog> {
  static final _served = DateFormat('h:mm a', 'en_US');

  late DateTime _day = widget.item.scheduledDate ?? DateTime.now();
  late TimeOfDay _time = switch (_served.tryParse(
    widget.item.scheduledTime ?? '',
  )) {
    final DateTime at => TimeOfDay.fromDateTime(at),
    null => const TimeOfDay(hour: 10, minute: 0),
  };

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(context.t('Reschedule')),
    content: SingleChildScrollView(
      child: _WhenFields(
        day: _day,
        time: _time,
        onDay: (value) => setState(() => _day = value),
        onTime: (value) => setState(() => _time = value),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      WriteBuilder(
        builder: (context, run) => FilledButton(
          onPressed: run == null
              ? null
              : () => run(
                  () => ref
                      .read(followUpRepositoryProvider)
                      .reschedule(
                        widget.item.id,
                        date: formatApiDate(_day),
                        time: _apiTime(_time),
                      ),
                  success: 'Follow-up rescheduled',
                  onSuccess: () {
                    _followUpsChanged(
                      ProviderScope.containerOf(context, listen: false),
                    );
                    Navigator.pop(context);
                  },
                ),
          child: Text(context.t('Save')),
        ),
      ),
    ],
  );
}

class CreateFollowUpSheet extends ConsumerStatefulWidget {
  const CreateFollowUpSheet({super.key});

  @override
  ConsumerState<CreateFollowUpSheet> createState() =>
      _CreateFollowUpSheetState();
}

class _CreateFollowUpSheetState extends ConsumerState<CreateFollowUpSheet> {
  final _notes = TextEditingController();
  Lead? _lead;
  String _search = '';
  DateTime _day = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _time = const TimeOfDay(hour: 10, minute: 0);

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final lead = _lead;
    if (lead == null) throw const ApiException(message: 'Choose a lead');
    final notes = _notes.text.trim();
    await ref.read(followUpRepositoryProvider).create({
      'lead_id': lead.id,
      'scheduled_date': formatApiDate(_day),
      'scheduled_time': _apiTime(_time),
      if (notes.isNotEmpty) 'notes': notes,
    });
  }

  Widget _picker() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SearchField(
        hint: 'Search leads...',
        initialValue: _search,
        onChanged: (value) => setState(() => _search = value),
      ),
      ref
          .watch(_leadChoicesProvider(_search))
          .when(
            loading: () => const LinearProgressIndicator(),
            error: (error, _) => Row(
              children: [
                Expanded(
                  child: Text(
                    context.t(errorMessage(error)),
                    style: TextStyle(color: context.desk.error),
                  ),
                ),
                TextButton(
                  onPressed: () =>
                      ref.invalidate(_leadChoicesProvider(_search)),
                  child: Text(context.t('Retry')),
                ),
              ],
            ),
            data: (found) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (found.items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(context.t('No leads found')),
                  ),
                for (final lead in found.items)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(lead.name),
                    subtitle: lead.company == null ? null : Text(lead.company!),
                    onTap: () => setState(() => _lead = lead),
                  ),
                if (found.total > found.items.length)
                  Text(context.t('Search to find more leads.')),
              ],
            ),
          ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final lead = _lead;
    return SheetFrame(
      title: 'New follow-up',
      children: [
        if (lead == null)
          _picker()
        else
          InputChip(
            label: Text(lead.name, overflow: TextOverflow.ellipsis),
            deleteButtonTooltipMessage: context.t('Change'),
            onDeleted: () => setState(() => _lead = null),
          ),
        _WhenFields(
          day: _day,
          time: _time,
          onDay: (value) => setState(() => _day = value),
          onTime: (value) => setState(() => _time = value),
        ),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 4,
          decoration: InputDecoration(labelText: context.t('Notes (optional)')),
        ),
        WriteButton(
          label: 'Create Follow-up',
          success: 'Follow-up created',
          write: _create,
          onSuccess: () {
            _followUpsChanged(
              ProviderScope.containerOf(context, listen: false),
            );
            Navigator.pop(context);
          },
        ),
      ],
    );
  }
}
