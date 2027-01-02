import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/data_scope.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/meeting_item.dart';
import 'package:perioxia_crm/data/repositories/meeting_repository.dart';
import 'package:perioxia_crm/features/appointments/presentation/month_calendar.dart';
import 'package:perioxia_crm/features/appointments/presentation/new_appointment_screen.dart';
import 'package:perioxia_crm/features/appointments/providers/appointments_provider.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/paged_list.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';
import 'package:perioxia_crm/shared/widgets/status_badge.dart';

const _buckets = <String?, String>{
  null: 'All',
  'today': 'Today',
  'upcoming': 'Upcoming',
  'overdue': 'Overdue',
  'completed': 'Completed',
};

class AppointmentsScreen extends ConsumerStatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  ConsumerState<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends ConsumerState<AppointmentsScreen> {
  late final _list = PagedListController<MeetingItem>(
    (skip, limit) => ref
        .read(meetingRepositoryProvider)
        .list(
          bucket: ref.read(appointmentBucketProvider),
          skip: skip,
          limit: limit,
        ),
  );

  bool _calendar = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  int? _day;

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  void _changed() {
    ref.invalidate(appointmentSummaryProvider);
    ref.invalidate(appointmentMonthProvider);
    _list.refresh();
  }

  Future<void> _create() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const NewAppointmentScreen()),
    );
    if (created == true && mounted) _changed();
  }

  @override
  Widget build(BuildContext context) {
    final bucket = ref.watch(appointmentBucketProvider);
    ref.listen(appointmentBucketProvider, (_, _) => _list.reload());
    ref.listen(dataScopeProvider, (_, _) {
      ref.invalidate(appointmentSummaryProvider);
    });
    final summary = ref.watch(appointmentSummaryProvider);
    // `when`, not the last value, which would be another team's after a switch.
    final counts = summary.when(
      data: (counts) => counts,
      loading: () => null,
      error: (_, _) => null,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('Appointments')),
        actions: [
          IconButton(
            tooltip: context.t(_calendar ? 'List' : 'Calendar'),
            icon: Icon(_calendar ? Icons.list : Icons.calendar_month_outlined),
            onPressed: () => setState(() {
              _calendar = !_calendar;
              _day = null;
            }),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add),
        label: Text(context.t('New Appointment')),
      ),
      body: _calendar
          ? _calendarView()
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      for (final entry in _buckets.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(_chipLabel(context, entry, counts)),
                            selected: entry.key == bucket,
                            onSelected: (_) => ref
                                .read(appointmentBucketProvider.notifier)
                                .select(entry.key),
                          ),
                        ),
                    ],
                  ),
                ),
                summary.when(
                  loading: () => const SizedBox.shrink(),
                  error: (error, _) => TextButton.icon(
                    onPressed: () => ref.invalidate(appointmentSummaryProvider),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(context.t('Could not load the counts. Retry')),
                  ),
                  data: (counts) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      [
                        '${context.t('Completed (week)')}: ${counts.completedWeek}',
                        '${context.t('Cancelled (week)')}: ${counts.cancelledWeek}',
                        '${context.t('Total scheduled')}: ${counts.totalScheduled}',
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.desk.textMuted,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PagedListView<MeetingItem>(
                    controller: _list,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                    emptyTitle: 'No appointments',
                    emptyIcon: Icons.event_available_outlined,
                    itemBuilder: (context, item) => _MeetingCard(
                      key: ValueKey(item.id),
                      item: item,
                      onChanged: _changed,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _calendarView() => AsyncView<List<MeetingItem>>(
    value: ref.watch(appointmentMonthProvider(_month)),
    onRetry: () => ref.invalidate(appointmentMonthProvider(_month)),
    data: (meetings) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
      children: [
        MonthCalendar(
          month: _month,
          meetings: meetings,
          selected: _day,
          onSelect: (day) => setState(() => _day = day),
          onMonth: (month) => setState(() {
            _month = month;
            _day = null;
          }),
        ),
        for (final item in meetings.reversed)
          if (_day == null || item.startsAt?.toLocal().day == _day)
            _MeetingCard(
              key: ValueKey(item.id),
              item: item,
              onChanged: _changed,
            ),
        if (meetings.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(child: Text(context.t('No appointments'))),
          ),
      ],
    ),
  );

  String _chipLabel(
    BuildContext context,
    MapEntry<String?, String> bucket,
    MeetingSummary? counts,
  ) {
    final count = switch (bucket.key) {
      'today' => counts?.today,
      'upcoming' => counts?.upcoming,
      'overdue' => counts?.overdue,
      _ => null,
    };
    final label = context.t(bucket.value);
    return count == null ? label : '$label $count';
  }
}

class _MeetingCard extends ConsumerWidget {
  const _MeetingCard({super.key, required this.item, required this.onChanged});

  final MeetingItem item;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = appRoleOf(ref.watch(authProvider).user);
    final lead = item.leadId;
    final status = switch (item.status) {
      'scheduled' => 'Scheduled',
      'completed' => 'Completed',
      'cancelled' => 'Cancelled',
      _ => item.status,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    item.subject,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 8),
                StatusBadge(
                  label: status,
                  color: switch (item.status) {
                    'completed' => context.desk.success,
                    'cancelled' => context.desk.error,
                    _ => context.desk.accent,
                  },
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                formatDateTime(item.startsAt),
                if ((item.location ?? '').isNotEmpty) item.location!,
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
            ),
            if (lead != null)
              TextButton.icon(
                onPressed: canAccess('/leads/$lead', role)
                    ? () => context.push('/leads/$lead')
                    : null,
                icon: const Icon(Icons.person_outline, size: 16),
                label: Text(item.leadName ?? '#$lead'),
              ),
            if (item.isScheduled)
              WriteBuilder(
                builder: (context, run) {
                  VoidCallback? set(String status, String success) =>
                      run == null
                      ? null
                      : () => run(
                          () => ref
                              .read(meetingRepositoryProvider)
                              .setStatus(item.id, status),
                          success: success,
                          onSuccess: onChanged,
                        );
                  return Wrap(
                    spacing: 8,
                    children: [
                      TextButton(
                        onPressed: set('completed', 'Appointment completed.'),
                        child: Text(context.t('Complete')),
                      ),
                      TextButton(
                        onPressed: set('cancelled', 'Appointment cancelled.'),
                        child: Text(context.t('Cancel appointment')),
                      ),
                    ],
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}
