import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';
import 'package:perioxia_crm/data/models/invoice.dart';
import 'package:perioxia_crm/features/invoices/presentation/catalog_widgets.dart';

class Metric {
  const Metric(this.label, this.value, {this.onTap});

  /// English source string.
  final String label;
  final String value;
  final VoidCallback? onTap;
}

/// Figure tiles, two to a row.
class MetricGrid extends StatelessWidget {
  const MetricGrid(this.metrics, {super.key});

  final List<Metric> metrics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final metric in metrics)
            SizedBox(
              width: (constraints.maxWidth - 8) / 2,
              child: Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: metric.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.t(metric.label),
                          style: TextStyle(
                            fontSize: 12,
                            color: context.desk.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          metric.value,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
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

Color severityColor(BuildContext context, String severity) =>
    switch (severity) {
      'High' => context.desk.error,
      'Medium' => context.desk.warning,
      _ => context.desk.info,
    };

/// A tap opens the evidence, as the web's alert drawer does.
class AlertCard extends StatelessWidget {
  const AlertCard(this.alert, {super.key});

  final PurchaseAlert alert;

  void _open(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.t('{severity} severity', {
                'severity': context.t(alert.severity),
              }),
              style: TextStyle(color: severityColor(context, alert.severity)),
            ),
            Text(alert.title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(alert.message),
            const SizedBox(height: 12),
            Text(
              context.t('Evidence'),
              style: Theme.of(context).textTheme.titleSmall,
            ),
            for (final line in alert.evidence) Text(line),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _open(context),
      child: SectionCard(
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            children: [
              Text(
                alert.title,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                context.t(alert.severity),
                style: TextStyle(color: severityColor(context, alert.severity)),
              ),
            ],
          ),
          Text(alert.message),
          Text(
            '${context.t(alert.category)} · ${context.t(alert.detected)}',
            style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
          ),
          if (alert.evidence.isNotEmpty)
            Text(
              alert.evidence.first,
              style: TextStyle(fontSize: 12, color: context.desk.textSecondary),
            ),
        ],
      ),
    );
  }
}
