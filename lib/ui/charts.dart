import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../logic/analytics.dart';
import '../theme/app_theme.dart';

String bucketLabel(DateTime d, Granularity g) => switch (g) {
      Granularity.day => DateFormat('d MMM').format(d),
      Granularity.week => DateFormat('d MMM').format(d),
      Granularity.month => DateFormat('MMM yy').format(d),
    };

FlTitlesData _titles(BuildContext context, List<String> labels, String Function(double) yFmt) {
  final style = TextStyle(fontSize: 10.5, color: context.surfaces.muted);
  final step = (labels.length / 6).ceil().clamp(1, 999);
  return FlTitlesData(
    topTitles: const AxisTitles(),
    rightTitles: const AxisTitles(),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 38,
        getTitlesWidget: (v, meta) =>
            v == meta.max ? const SizedBox() : Text(yFmt(v), style: style),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.round();
          if (i < 0 || i >= labels.length || i % step != 0 || v != i) return const SizedBox();
          return Padding(padding: const EdgeInsets.only(top: 6), child: Text(labels[i], style: style));
        },
      ),
    ),
  );
}

FlGridData _grid(BuildContext context) => FlGridData(
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => FlLine(color: context.surfaces.border, strokeWidth: 1, dashArray: [4, 4]),
    );

/// Line chart for one or more series. Null values break the line.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.labels,
    required this.series,
    required this.colors,
    this.names,
    this.minY = 0,
    this.maxY,
    required this.yFormat,
    this.height = 220,
    this.targetLines = const [],
  });

  /// Dashed horizontal reference lines (value, colour).
  final List<(double, Color)> targetLines;

  final List<String> labels;
  final List<List<double?>> series;
  final List<Color> colors;
  final List<String>? names;
  final double minY;
  final double? maxY;
  final String Function(double) yFormat;
  final double height;

  @override
  Widget build(BuildContext context) {
    final bars = <LineChartBarData>[];
    for (var s = 0; s < series.length; s++) {
      final spots = <FlSpot>[
        for (var i = 0; i < series[s].length; i++)
          series[s][i] == null ? FlSpot.nullSpot : FlSpot(i.toDouble(), series[s][i]!),
      ];
      bars.add(LineChartBarData(
        spots: spots,
        isCurved: true,
        preventCurveOverShooting: true,
        curveSmoothness: .25,
        color: colors[s],
        barWidth: 2.5,
        dotData: FlDotData(show: labels.length <= 12),
        belowBarData: BarAreaData(
          show: s == 0,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [colors[s].withValues(alpha: .25), colors[s].withValues(alpha: 0)],
          ),
        ),
      ));
    }
    return Column(children: [
      SizedBox(
        height: height,
        child: LineChart(
          LineChartData(
            minY: minY,
            maxY: maxY,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, labels, yFormat),
            lineBarsData: bars,
            extraLinesData: ExtraLinesData(horizontalLines: [
              for (final (v, c) in targetLines)
                HorizontalLine(y: v, color: c.withValues(alpha: .7), strokeWidth: 1.2, dashArray: [6, 4]),
            ]),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => context.isDark ? const Color(0xFF27272A) : const Color(0xFF18181B),
                getTooltipItems: (spots) => [
                  for (final sp in spots)
                    LineTooltipItem(
                      '${names != null ? '${names![sp.barIndex]}: ' : ''}${yFormat(sp.y)}'
                      '${sp.barIndex == 0 ? '\n${labels[sp.x.toInt()]}' : ''}',
                      TextStyle(color: colors[sp.barIndex], fontWeight: FontWeight.w600, fontSize: 12),
                    ),
                ],
              ),
            ),
          ),
          duration: const Duration(milliseconds: 400),
        ),
      ),
      if (names != null)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 14, children: [
            for (var i = 0; i < names!.length; i++) Legend(names![i], colors[i]),
          ]),
        ),
    ]);
  }
}

/// Stacked bar chart (e.g. calls split into sales / no sale).
class StackedBars extends StatelessWidget {
  const StackedBars({super.key, required this.labels, required this.stacks, required this.colors, required this.names, this.height = 220});
  final List<String> labels;
  final List<List<double>> stacks; // stacks[i] = values per series for bucket i
  final List<Color> colors;
  final List<String> names;
  final double height;

  @override
  Widget build(BuildContext context) {
    final maxY = stacks.fold<double>(0, (m, s) => s.fold<double>(0, (a, b) => a + b) > m ? s.fold<double>(0, (a, b) => a + b) : m);
    final w = labels.isEmpty ? 10.0 : (300 / labels.length).clamp(4.0, 22.0);
    return Column(children: [
      SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            maxY: maxY == 0 ? 1 : maxY * 1.15,
            gridData: _grid(context),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, labels, (v) => v.toStringAsFixed(0)),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => context.isDark ? const Color(0xFF27272A) : const Color(0xFF18181B),
                getTooltipItem: (g, gi, rod, ri) => BarTooltipItem(
                  '${labels[g.x]}\n${[for (var i = 0; i < names.length; i++) '${names[i]}: ${stacks[g.x][i].toStringAsFixed(0)}'].join('\n')}',
                  const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < stacks.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: stacks[i].fold(0, (a, b) => a + b),
                    width: w,
                    borderRadius: BorderRadius.circular(4),
                    rodStackItems: () {
                      var from = 0.0;
                      return [
                        for (var s = 0; s < stacks[i].length; s++)
                          BarChartRodStackItem(from, from += stacks[i][s], colors[s]),
                      ];
                    }(),
                  ),
                ]),
            ],
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Wrap(spacing: 14, children: [for (var i = 0; i < names.length; i++) Legend(names[i], colors[i])]),
      ),
    ]);
  }
}

class Legend extends StatelessWidget {
  const Legend(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: context.text.bodySmall),
      ]);
}

/// Simple ranked horizontal bars with percentages.
class RankBars extends StatelessWidget {
  const RankBars({super.key, required this.items, this.color = AppColors.emerald});
  final List<MapEntry<String, int>> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final total = items.fold<int>(0, (a, b) => a + b.value);
    return Column(children: [
      for (final e in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(e.key, style: context.text.bodyMedium)),
              Text('${(e.value / total * 100).round()}%',
                  style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
            ]),
            const SizedBox(height: 6),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: e.value / items.first.value),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(value: v, minHeight: 7, color: color),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Donut chart for outcome splits.
class Donut extends StatelessWidget {
  const Donut({super.key, required this.values, required this.colors, required this.names, required this.center});
  final List<double> values;
  final List<Color> colors;
  final List<String> names;
  final String center;

  @override
  Widget build(BuildContext context) {
    final total = values.fold<double>(0, (a, b) => a + b);
    return Row(children: [
      SizedBox(
        width: 150,
        height: 150,
        child: Stack(alignment: Alignment.center, children: [
          PieChart(PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 48,
            sections: [
              for (var i = 0; i < values.length; i++)
                PieChartSectionData(value: values[i], color: colors[i], radius: 18, showTitle: false),
            ],
          )),
          Text(center, style: context.text.titleLarge),
        ]),
      ),
      const SizedBox(width: 20),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var i = 0; i < values.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Legend(names[i], colors[i]),
                const Spacer(),
                Text(total == 0 ? '—' : '${(values[i] / total * 100).round()}%',
                    style: context.text.bodySmall?.copyWith(fontWeight: FontWeight.w600)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}
