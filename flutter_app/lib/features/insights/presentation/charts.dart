import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:perioxia_crm/core/format/format.dart';
import 'package:perioxia_crm/core/i18n/i18n.dart';
import 'package:perioxia_crm/core/theme/desk_colors.dart';

/// One line of a [TrendChart]. [name] is already translated; [values] line up
/// with the chart's labels.
class ChartSeries {
  const ChartSeries(this.name, this.values, this.color, {this.money = false});

  final String name;
  final List<num> values;
  final Color color;

  /// Shown as rupees in the legend's tooltip.
  final bool money;

  String show(num value) => money ? formatInr(value) : formatAmount(value);
}

String formatAmount(num value) =>
    value == value.roundToDouble() ? '${value.round()}' : '$value';

TextStyle _axisStyle(BuildContext context) =>
    TextStyle(fontSize: 10, color: context.desk.textMuted);

Widget _axisText(TitleMeta meta, String text, TextStyle style) =>
    SideTitleWidget(
      meta: meta,
      space: 4,
      child: Text(text, style: style, textScaler: TextScaler.noScaling),
    );

/// Every [_step]th label is printed, so that they never collide.
int _step(int count, double width) =>
    (count / (width / 48).floor().clamp(1, count < 1 ? 1 : count)).ceil().clamp(
      1,
      1000,
    );

FlTitlesData _titles(
  BuildContext context,
  List<String> labels,
  double width, {
  required bool money,
}) {
  final style = _axisStyle(context);
  final step = _step(labels.length, width - 44);
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 44,
        maxIncluded: false,
        getTitlesWidget: (value, meta) => _axisText(
          meta,
          money ? formatInrCompact(value) : meta.formattedValue,
          style,
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 22,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final index = value.round();
          final shown =
              index == value &&
              index >= 0 &&
              index < labels.length &&
              index % step == 0;
          return shown
              ? _axisText(meta, labels[index], style)
              : const SizedBox.shrink();
        },
      ),
    ),
  );
}

FlGridData _grid(BuildContext context) => FlGridData(
  drawVerticalLine: false,
  getDrawingHorizontalLine: (_) =>
      FlLine(color: context.desk.border, strokeWidth: 1),
);

class _NoData extends StatelessWidget {
  const _NoData();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(
      child: Text(
        context.t('No data yet'),
        style: TextStyle(color: context.desk.textSecondary),
      ),
    ),
  );
}

class ChartLegend extends StatelessWidget {
  const ChartLegend(this.entries, {super.key});

  final List<({String label, Color color})> entries;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 4,
    children: [
      for (final entry in entries)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 8, height: 8, color: entry.color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                entry.label,
                style: TextStyle(
                  fontSize: 12,
                  color: context.desk.textSecondary,
                ),
              ),
            ),
          ],
        ),
    ],
  );
}

/// Lines over shared labels. Touching a point names it with its values.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.labels,
    required this.series,
    this.step = false,
    this.area = false,
    this.height = 180,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final bool step;
  final bool area;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const _NoData();
    final money = series.every((s) => s.money);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: height,
          child: LayoutBuilder(
            builder: (context, constraints) => LineChart(
              LineChartData(
                minY: 0,
                gridData: _grid(context),
                borderData: FlBorderData(show: false),
                titlesData: _titles(
                  context,
                  labels,
                  constraints.maxWidth,
                  money: money,
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) => context.desk.surface,
                    tooltipBorder: BorderSide(color: context.desk.border),
                    getTooltipItems: (spots) => [
                      for (final (i, spot) in spots.indexed)
                        LineTooltipItem(
                          '${i == 0 ? '${labels[spot.x.round()]}\n' : ''}'
                          '${series[spot.barIndex].name}: '
                          '${series[spot.barIndex].show(spot.y)}',
                          TextStyle(
                            fontSize: 11,
                            color: series[spot.barIndex].color,
                          ),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  for (final line in series)
                    LineChartBarData(
                      spots: [
                        for (final (i, value) in line.values.indexed)
                          FlSpot(i.toDouble(), value.toDouble()),
                      ],
                      color: line.color,
                      barWidth: 2,
                      isStepLineChart: step,
                      dotData: FlDotData(show: labels.length < 3),
                      belowBarData: BarAreaData(
                        show: area,
                        color: line.color.withValues(alpha: 0.12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (series.length > 1) ...[
          const SizedBox(height: 8),
          ChartLegend([
            for (final line in series) (label: line.name, color: line.color),
          ]),
        ],
      ],
    );
  }
}

/// One upright bar per label.
class ColumnsChart extends StatelessWidget {
  const ColumnsChart({
    super.key,
    required this.labels,
    required this.values,
    this.money = false,
    this.height = 160,
  });

  final List<String> labels;
  final List<num> values;
  final bool money;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const _NoData();
    final colors = [
      context.desk.accent,
      context.desk.info,
      context.desk.warning,
      context.desk.success,
      context.desk.textMuted,
    ];
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => BarChart(
          BarChartData(
            minY: 0,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(
              context,
              [
                for (final label in labels)
                  label.length > 8 ? '${label.substring(0, 7)}…' : label,
              ],
              constraints.maxWidth,
              money: money,
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipColor: (_) => context.desk.surface,
                tooltipBorder: BorderSide(color: context.desk.border),
                getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                  '${labels[group.x]}\n'
                  '${money ? formatInr(rod.toY) : formatAmount(rod.toY)}',
                  TextStyle(fontSize: 11, color: context.desk.textPrimary),
                ),
              ),
            ),
            barGroups: [
              for (final (i, value) in values.indexed)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: value.toDouble(),
                      width: 16,
                      color: colors[i % colors.length],
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(3),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A ring of shares with the count of each beside its name.
class DonutChart extends StatelessWidget {
  const DonutChart(this.slices, {super.key});

  /// Labels arrive translated.
  final List<({String label, num value, Color color})> slices;

  @override
  Widget build(BuildContext context) {
    final total = slices.fold<num>(0, (sum, s) => sum + s.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (total > 0) ...[
          SizedBox(
            height: 140,
            child: PieChart(
              PieChartData(
                centerSpaceRadius: 42,
                sectionsSpace: 3,
                sections: [
                  for (final slice in slices)
                    if (slice.value > 0)
                      PieChartSectionData(
                        value: slice.value.toDouble(),
                        color: slice.color,
                        radius: 22,
                        showTitle: false,
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
        ChartLegend([
          for (final slice in slices)
            (
              label: '${slice.label} ${formatAmount(slice.value)}',
              color: slice.color,
            ),
        ]),
      ],
    );
  }
}

/// A horizontal bar per row: its name, its figure and how much of the track it
/// fills.
class ShareBars extends StatelessWidget {
  const ShareBars(this.rows, {super.key, this.color});

  /// Labels arrive translated or are names.
  final List<({String label, String value, double share})> rows;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const _NoData();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(row.label)),
                    const SizedBox(width: 8),
                    Flexible(child: Text(row.value, textAlign: TextAlign.end)),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: row.share.clamp(0, 1).toDouble(),
                  minHeight: 6,
                  color: color ?? context.desk.accent,
                  backgroundColor: context.desk.border,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Paid against outstanding on one track, as on the web's revenue strip.
class RevenueSplitBar extends StatelessWidget {
  const RevenueSplitBar({
    super.key,
    required this.total,
    required this.paid,
    required this.outstanding,
  });

  final num total;
  final num paid;
  final num outstanding;

  @override
  Widget build(BuildContext context) {
    int flex(num part) =>
        total > 0 ? (part / total * 1000).round().clamp(0, 1000) : 0;
    final paidFlex = flex(paid);
    final dueFlex = flex(outstanding).clamp(0, 1000 - paidFlex);
    final rest = 1000 - paidFlex - dueFlex;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          formatInr(total),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (paidFlex > 0)
                  Expanded(
                    flex: paidFlex,
                    child: ColoredBox(color: context.desk.success),
                  ),
                if (dueFlex > 0)
                  Expanded(
                    flex: dueFlex,
                    child: ColoredBox(color: context.desk.warning),
                  ),
                if (rest > 0)
                  Expanded(
                    flex: rest,
                    child: ColoredBox(color: context.desk.border),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        ChartLegend([
          (
            label: '${context.t('Paid')} ${formatInr(paid)}',
            color: context.desk.success,
          ),
          (
            label: '${context.t('Outstanding')} ${formatInr(outstanding)}',
            color: context.desk.warning,
          ),
        ]),
      ],
    );
  }
}
