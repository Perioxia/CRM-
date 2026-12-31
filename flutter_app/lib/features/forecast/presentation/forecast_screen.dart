import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/router/access.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/forecast.dart';
import 'package:perioxia_crm/data/repositories/forecast_repository.dart';
import 'package:perioxia_crm/features/auth/providers/auth_provider.dart';
import 'package:perioxia_crm/features/deals/presentation/pipeline_widgets.dart';
import 'package:perioxia_crm/features/deals/providers/pipeline_revision.dart';
import 'package:perioxia_crm/features/forecast/providers/forecast_providers.dart';
import 'package:perioxia_crm/shared/widgets/async_view.dart';
import 'package:perioxia_crm/shared/widgets/run_write.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String _percent(num? ratio) =>
    ratio == null ? '—' : '${(ratio * 100).round()}%';

/// Monthly quota against closed-won and weighted pipeline, by UTC month.
class ForecastScreen extends ConsumerStatefulWidget {
  const ForecastScreen({super.key});

  @override
  ConsumerState<ForecastScreen> createState() => _ForecastScreenState();
}

class _ForecastScreenState extends ConsumerState<ForecastScreen> {
  final int _thisYear = DateTime.now().toUtc().year;
  late Period _period = (year: _thisYear, month: DateTime.now().toUtc().month);

  @override
  Widget build(BuildContext context) {
    final provider = forecastProvider(_period);
    final role = appRoleOf(ref.watch(authProvider).user);
    final canEdit =
        role == AppRole.manager || role == AppRole.md || role == AppRole.admin;
    return Scaffold(
      appBar: AppBar(title: Text(context.t('Forecast'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              spacing: 12,
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<int>(
                    initialValue: _period.month,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: context.t('Month')),
                    items: [
                      for (final (index, name) in _months.indexed)
                        DropdownMenuItem(
                          value: index + 1,
                          child: Text(
                            context.t(name),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (month) => setState(
                      () => _period = (
                        year: _period.year,
                        month: month ?? _period.month,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<int>(
                    initialValue: _period.year,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: context.t('Year')),
                    items: [
                      for (var y = _thisYear - 2; y <= _thisYear + 1; y++)
                        DropdownMenuItem(value: y, child: Text('$y')),
                    ],
                    onChanged: (year) => setState(
                      () => _period = (
                        year: year ?? _period.year,
                        month: _period.month,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: AsyncView<List<ForecastRow>>(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              isEmpty: (rows) => rows.isEmpty,
              emptyTitle: 'No users in scope for this period.',
              data: (rows) => RefreshIndicator(
                onRefresh: () => ref.refresh(provider.future),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: rows.length,
                  itemBuilder: (context, index) => _RowCard(
                    row: rows[index],
                    period: _period,
                    canEdit: canEdit,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RowCard extends ConsumerWidget {
  const _RowCard({
    required this.row,
    required this.period,
    required this.canEdit,
  });

  final ForecastRow row;
  final Period period;
  final bool canEdit;

  Future<void> _editQuota(
    BuildContext context,
    WidgetRef ref,
    WriteRunner run,
  ) async {
    final amount = await showDialog<String>(
      context: context,
      builder: (_) => _QuotaDialog(row: row),
    );
    if (amount == null || !context.mounted) return;
    final repository = ref.read(forecastRepositoryProvider);
    final revision = ref.read(pipelineRevisionProvider.notifier);
    await run(() async {
      await repository.setQuota(
        userId: row.userId,
        year: period.year,
        month: period.month,
        amount: amount,
      );
      revision.bump();
    }, success: 'Quota saved');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Section(
    children: [
      Text(row.fullName, style: Theme.of(context).textTheme.titleMedium),
      if (row.email != null)
        Text(
          row.email!,
          style: TextStyle(fontSize: 13, color: context.desk.textSecondary),
        ),
      const SizedBox(height: 8),
      InfoRow('Quota', formatInr(row.quota), bold: true),
      InfoRow('Closed won', formatInr(row.closedWon)),
      InfoRow('Weighted pipeline', formatInr(row.openWeighted)),
      InfoRow('Closed %', _percent(row.closedRatio)),
      InfoRow('Pipeline %', _percent(row.pipelineRatio)),
      if (canEdit)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: WriteBuilder(
            builder: (context, run) => TextButton.icon(
              onPressed: run == null
                  ? null
                  : () => _editQuota(context, ref, run),
              icon: const Icon(Icons.edit_outlined),
              label: Text(context.t('Set quota')),
            ),
          ),
        ),
    ],
  );
}

class _QuotaDialog extends StatefulWidget {
  const _QuotaDialog({required this.row});

  final ForecastRow row;

  @override
  State<_QuotaDialog> createState() => _QuotaDialogState();
}

class _QuotaDialogState extends State<_QuotaDialog> {
  final _form = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.row.quota == 0 ? '' : plainAmount(widget.row.quota),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(context.t('Quota for {name}', {'name': widget.row.fullName})),
    content: Form(
      key: _form,
      child: TextFormField(
        controller: _amount,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: context.t('Amount (₹)')),
        validator: (value) {
          final error = amountError(value ?? '');
          return error == null ? null : context.t(error);
        },
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(context.t('Cancel')),
      ),
      FilledButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, cleanAmount(_amount.text));
          }
        },
        child: Text(context.t('Save')),
      ),
    ],
  );
}
