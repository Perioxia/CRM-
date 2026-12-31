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

class AlertCard extends StatelessWidget {
  const AlertCard(this.alert, {super.key});

  final PurchaseAlert alert;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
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
              style: TextStyle(
                color: alert.severity == 'High'
                    ? context.desk.error
                    : context.desk.warning,
              ),
            ),
          ],
        ),
        Text(alert.message),
      ],
    );
  }
}
