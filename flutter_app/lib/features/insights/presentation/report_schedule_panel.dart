import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/network/api_exception.dart';
import 'package:perioxia_crm/data/models/insights.dart';
import 'package:perioxia_crm/data/repositories/insights_repository.dart';
import 'package:perioxia_crm/features/company_admin/presentation/admin_widgets.dart';
import 'package:perioxia_crm/features/insights/presentation/insight_widgets.dart';
import 'package:perioxia_crm/features/insights/providers/insights_providers.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

/// Emails a saved report's CSV to the admins and MDs.
class ReportSchedulePanel extends ConsumerWidget {
  const ReportSchedulePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(reportScheduleProvider)
      .when(
        loading: () => const LinearProgressIndicator(),
        error: (error, _) => Column(
          children: [
            Text(context.t(errorMessage(error))),
            TextButton(
              onPressed: () => ref.invalidate(reportScheduleProvider),
              child: Text(context.t('Retry')),
            ),
          ],
        ),
        data: (schedule) => _ScheduleForm(schedule),
      );
}

class _ScheduleForm extends ConsumerStatefulWidget {
  const _ScheduleForm(this.schedule);

  final ReportSchedule schedule;

  @override
  ConsumerState<_ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<_ScheduleForm> {
  late bool _enabled = widget.schedule.enabled;
  late String _frequency = widget.schedule.frequency ?? 'weekly';
  late int? _reportId = widget.schedule.reportId;

  @override
  Widget build(BuildContext context) {
    final reports =
        ref
            .watch(savedReportsProvider)
            .whenOrNull(data: (reports) => reports) ??
        const <SavedReport>[];
    final chosen = reports.any((r) => r.id == _reportId) ? _reportId : null;
    final lastSent = widget.schedule.lastSentAt;
    return Panel(
      title: context.t('Scheduled email'),
      children: [
        Muted(context.t('Email the CSV export to all admin and MD users.')),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(context.t('Enable schedule')),
          value: _enabled,
          onChanged: (value) => setState(() => _enabled = value),
        ),
        FilterSelect<String>(
          label: context.t('Frequency'),
          value: _frequency,
          options: [
            ('daily', context.t('Daily')),
            ('weekly', context.t('Weekly')),
          ],
          onChanged: (value) => setState(() => _frequency = value!),
        ),
        const SizedBox(height: 8),
        FilterSelect<int>(
          label: context.t('Saved report'),
          value: chosen,
          all: context.t('Select report…'),
          options: [for (final r in reports) (r.id, r.name)],
          onChanged: (value) => setState(() => _reportId = value),
        ),
        if (lastSent != null)
          Muted(
            context.t('Last sent: {time}', {'time': formatDateTime(lastSent)}),
          ),
        const SizedBox(height: 8),
        WriteBuilder(
          builder: (context, run) => FilledButton(
            onPressed: run == null
                ? null
                : () => run(
                    () => ref
                        .read(insightsRepositoryProvider)
                        .saveSchedule(
                          enabled: _enabled,
                          frequency: _frequency,
                          reportId: _reportId,
                        ),
                    success: 'Schedule saved',
                    onSuccess: () => ref.invalidate(reportScheduleProvider),
                  ),
            child: Text(context.t('Save schedule')),
          ),
        ),
      ],
    );
  }
}
