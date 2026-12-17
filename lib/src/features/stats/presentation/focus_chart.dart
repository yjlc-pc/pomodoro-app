import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

class FocusChart extends StatelessWidget {
  const FocusChart({
    super.key,
    required this.values,
    required this.labels,
    this.height = 180,
    this.barWidth = 16,
  });

  final List<int> values;
  final List<String> labels;

  /// Chart box height. The wrist gives the whole page ~160dp, so callers there
  /// pass something much smaller; the default is the phone/desktop size and
  /// must stay 180 so existing layouts are byte-for-byte unchanged.
  final double height;

  /// Rod width. Seven bars in a 124dp wrist column need ~8dp each: with the
  /// 16dp default the bars alone would overflow the plot area.
  final double barWidth;

  @override
  Widget build(BuildContext context) {
    assert(values.isNotEmpty && values.length == labels.length);
    final scheme = Theme.of(context).colorScheme;

    final maxValue = values.fold<int>(0, (m, v) => v > m ? v : m);
    if (maxValue == 0) {
      // An empty axis frame reads as "the chart is broken". Say what is
      // actually true instead.
      return SizedBox(
        height: height,
        child: Center(
          child: Text(
            '本周还没有专注记录',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
      );
    }

    final top = maxValue * 1.2;
    // A short chart cannot spare the desktop's 28dp label band plus 8dp gap:
    // the bars would be squeezed into a sliver of the already tiny box.
    final compactAxis = height < 140;

    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: top,
          alignment: BarChartAlignment.spaceAround,
          // Each rod answers "how much" on hover/tap; the axis carries no
          // numbers, so without this the bar heights were only relative.
          barTouchData: BarTouchData(
            enabled: true,
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => scheme.inverseSurface,
              getTooltipItem: (group, groupIndex, rod, rodIndex) =>
                  BarTooltipItem(
                    '${rod.toY.round()} 分钟',
                    TextStyle(
                      color: scheme.onInverseSurface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
            ),
          ),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: compactAxis ? 16 : 28,
                getTitlesWidget: (value, meta) {
                  final index = value.toInt();
                  if (index < 0 || index >= labels.length) {
                    return const SizedBox.shrink();
                  }
                  final isToday = index == labels.length - 1;
                  return SideTitleWidget(
                    meta: meta,
                    space: compactAxis ? 2 : 8,
                    child: Text(
                      labels[index],
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        // The last rod is today and is the only one in the
                        // accent colour; bolding its label is what makes that
                        // readable as "today" rather than as a stray bar.
                        color: isToday
                            ? scheme.primary
                            : scheme.onSurfaceVariant,
                        fontWeight: isToday ? FontWeight.w700 : null,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (var i = 0; i < values.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: values[i].toDouble(),
                    width: barWidth,
                    // Today's bar uses primary; past days drop to the neutral
                    // role instead of a hand-tuned alpha of primary.
                    color: i == values.length - 1
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(4),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
