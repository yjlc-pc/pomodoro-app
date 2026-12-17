import 'package:flutter/material.dart';
import '../domain/focus_stats_store.dart';

class StatsSummary extends StatelessWidget {
  const StatsSummary({super.key, required this.store, this.vertical = false});

  final FocusStatsStore store;

  /// Stacks the two cards instead of placing them side by side. Used on the
  /// wrist layout, where two cards cannot share ~112dp.
  final bool vertical;

  static const _previousLabels = {'本周': '上周', '本月': '上月'};

  @override
  Widget build(BuildContext context) {
    final week = store.weekSummary();
    final month = store.monthSummary();

    // Two cards reading "0 番茄 · 0 分钟" side by side is worse than no cards:
    // it looks like a report about nothing. With no activity in either period
    /// there is nothing to compare, so render nothing.
    if (week.pomodoroCount == 0 &&
        week.focusMinutes == 0 &&
        month.pomodoroCount == 0 &&
        month.focusMinutes == 0) {
      return const SizedBox.shrink();
    }

    final weekCard = _PeriodCard(
      title: '本周',
      previousLabel: _previousLabels['本周']!,
      current: week,
      previous: store.previousWeekSummary(),
      compact: vertical,
    );
    final monthCard = _PeriodCard(
      title: '本月',
      previousLabel: _previousLabels['本月']!,
      current: month,
      previous: store.previousMonthSummary(),
      compact: vertical,
    );

    if (vertical) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [weekCard, const SizedBox(height: 8), monthCard],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: weekCard),
        const SizedBox(width: 16),
        Expanded(child: monthCard),
      ],
    );
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.title,
    required this.previousLabel,
    required this.current,
    required this.previous,
    this.compact = false,
  });

  final String title;
  final String previousLabel;
  final PeriodSummary current;
  final PeriodSummary previous;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final change = FocusStatsStore.changePercent(current, previous);
    final countDiff = current.pomodoroCount - previous.pomodoroCount;

    final String trendLabel;
    if (change == null) {
      trendLabel = '$previousLabel无专注';
    } else if (countDiff == 0) {
      // "较上周 +0 番茄" is a sentence that says nothing.
      trendLabel = '与$previousLabel持平';
    } else {
      final sign = countDiff > 0 ? '+' : '';
      trendLabel = '较$previousLabel $sign$countDiff 番茄';
    }

    final trendColor = change == null
        ? scheme.onSurfaceVariant
        : countDiff >= 0
        ? scheme.primary
        : scheme.error;
    final gap = compact ? 4.0 : 8.0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: compact
            ? const EdgeInsets.fromLTRB(8, 6, 8, 6)
            : const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: (compact ? textTheme.labelSmall : textTheme.labelMedium)
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
            SizedBox(height: gap),
            Text(
              '${current.pomodoroCount} 番茄 · ${current.focusMinutes} 分钟',
              style: compact ? textTheme.titleSmall : textTheme.titleLarge,
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
            ),
            SizedBox(height: gap),
            Text(
              trendLabel,
              style: (compact ? textTheme.labelSmall : textTheme.bodySmall)
                  ?.copyWith(color: trendColor),
              maxLines: compact ? 2 : null,
              overflow: compact ? TextOverflow.ellipsis : null,
            ),
          ],
        ),
      ),
    );
  }
}
