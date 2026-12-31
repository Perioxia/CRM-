import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

/// One figure tile. [label], [value] and [sub] arrive translated.
class Kpi {
  const Kpi(
    this.label,
    this.value, {
    this.sub,
    this.change,
    this.trend,
    this.color,
    this.onTap,
  });

  final String label;
  final String value;
  final String? sub;
  final String? change;

  /// `up`, `down` or `flat`, as the server words it.
  final String? trend;
  final Color? color;
  final VoidCallback? onTap;
}

IconData trendIcon(String? trend) => switch (trend) {
  'up' => Icons.trending_up,
  'down' => Icons.trending_down,
  _ => Icons.trending_flat,
};

Color trendColor(BuildContext context, String? trend) => switch (trend) {
  'up' => context.desk.success,
  'down' => context.desk.error,
  _ => context.desk.textMuted,
};

/// Figure tiles, two to a row on a phone.
class KpiGrid extends StatelessWidget {
  const KpiGrid(this.kpis, {super.key});

  final List<Kpi> kpis;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 600 ? 4 : 2;
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final kpi in kpis)
            SizedBox(width: width, child: _tile(context, kpi)),
        ],
      );
    },
  );

  Widget _tile(BuildContext context, Kpi kpi) {
    final muted = TextStyle(fontSize: 12, color: context.desk.textSecondary);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: kpi.onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(kpi.label, style: muted),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  kpi.value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: kpi.color,
                  ),
                ),
              ),
              if (kpi.change != null)
                Row(
                  children: [
                    Icon(
                      trendIcon(kpi.trend),
                      size: 14,
                      color: trendColor(context, kpi.trend),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      kpi.change!,
                      style: muted.copyWith(
                        color: trendColor(context, kpi.trend),
                      ),
                    ),
                  ],
                ),
              if (kpi.sub != null) Text(kpi.sub!, style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

/// A `YYYY-MM-DD` filter that can be left open.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  /// Already translated.
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseApiDate(value) ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) onChanged(formatApiDate(picked));
  }

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () => _pick(context),
    child: InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: value == null
            ? const Icon(Icons.calendar_today_outlined, size: 18)
            : IconButton(
                tooltip: context.t('Clear'),
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => onChanged(null),
              ),
      ),
      child: Text(value == null ? context.t('Any') : formatDate(value)),
    ),
  );
}

/// A drop-down whose first entry, when [all] is given, means no filter.
class FilterSelect<T> extends StatelessWidget {
  const FilterSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.all,
  });

  /// Already translated, as are the option labels and [all].
  final String label;
  final T? value;
  final List<(T value, String label)> options;
  final ValueChanged<T?> onChanged;
  final String? all;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<T?>(
    key: ValueKey((label, value)),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      if (all != null) DropdownMenuItem<T?>(child: Text(all!)),
      // A stored value outside the offered list must still be shown.
      for (final (option, text) in [
        ...options,
        if (value case final current? when !options.any((o) => o.$1 == current))
          (current, '$current'),
      ])
        DropdownMenuItem<T?>(
          value: option,
          child: Text(text, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );
}

/// A titled card. [title] arrives translated; [link] names where [onLink] goes.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.title,
    required this.children,
    this.link,
    this.onLink,
  });

  final String title;
  final List<Widget> children;
  final String? link;
  final VoidCallback? onLink;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleSmall),
              if (link != null)
                TextButton(onPressed: onLink, child: Text(link!)),
            ],
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}
