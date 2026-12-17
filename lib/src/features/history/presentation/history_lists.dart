import 'package:flutter/material.dart';

import '../../../core/format/date_formats.dart';
import '../../stats/domain/focus_stats_store.dart';
import 'history_components.dart';

class DailyHistoryList extends StatefulWidget {
  const DailyHistoryList({
    super.key,
    required this.store,
    required this.compact,
  });

  final FocusStatsStore store;
  final bool compact;

  @override
  State<DailyHistoryList> createState() => _DailyHistoryListState();
}

class _DailyHistoryListState extends State<DailyHistoryList> {
  /// How many days are built up front.
  ///
  /// Retention is now ten years, so building every recorded day at once would
  /// mean a few thousand rows on one long-running install. Three months is more
  /// than anyone scrolls in one go; the rest is one tap away.
  static const int _pageSize = 90;

  /// Measured in pages, not in "all": the whole point of paging here is that
  /// the list never builds thousands of rows at once, and a single tap that
  /// expands the remaining ten years would put the freeze straight back.
  int _shown = _pageSize;

  @override
  Widget build(BuildContext context) {
    final stats =
        widget.store.dailyStats.where((s) => s.pomodoroCount > 0).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    if (stats.isEmpty) return const NoRecords();

    final today = widget.store.today;
    final visible = stats.take(_shown).toList();
    final remaining = stats.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.compact) const UnitsHeader(),
        HistoryCard(
          children: [
            for (final stat in visible)
              HistoryRow(
                title: stat.date == today
                    ? '今天'
                    : monthDayFormat.format(stat.date),
                subtitle: stat.date.year == today.year
                    ? shortWeekdayFormat.format(stat.date)
                    : '${stat.date.year}年 · '
                          '${shortWeekdayFormat.format(stat.date)}',
                pomodoroCount: stat.pomodoroCount,
                focusMinutes: stat.focusMinutes,
                highlight: stat.date == today,
                compact: widget.compact,
              ),
          ],
        ),
        if (remaining > 0 || _shown > _pageSize)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (remaining > 0)
                    TextButton(
                      onPressed: () => setState(() => _shown += _pageSize),
                      child: Text(
                        '显示更早的 ${remaining < _pageSize ? remaining : _pageSize} 天',
                      ),
                    ),
                  if (_shown > _pageSize)
                    TextButton(
                      onPressed: () => setState(() => _shown = _pageSize),
                      child: const Text('收起'),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class WeeklyHistoryList extends StatelessWidget {
  const WeeklyHistoryList({
    super.key,
    required this.store,
    required this.compact,
  });

  final FocusStatsStore store;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // 空周在这一层过滤；索引仍取 store 的原始桶位，所以「本周」不会错标到更早
    // 的一周。
    final buckets = store.weeklySummaries(count: 8);
    final rows = <Widget>[];
    for (var i = 0; i < buckets.length; i++) {
      final summary = buckets[i].summary;
      if (summary.pomodoroCount == 0 && summary.focusMinutes == 0) continue;
      final start = buckets[i].start;
      rows.add(
        HistoryRow(
          title: i == 0 ? '本周' : '$i 周前',
          subtitle: monthDayFormat.format(start),
          pomodoroCount: summary.pomodoroCount,
          focusMinutes: summary.focusMinutes,
          highlight: i == 0,
          compact: compact,
        ),
      );
    }
    if (rows.isEmpty) return const NoRecords();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) const UnitsHeader(),
        HistoryCard(children: rows),
      ],
    );
  }
}

class MonthlyHistoryList extends StatelessWidget {
  const MonthlyHistoryList({
    super.key,
    required this.store,
    required this.compact,
  });

  final FocusStatsStore store;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final buckets = store.monthlySummaries(count: 12);
    final rows = <Widget>[];
    for (var i = 0; i < buckets.length; i++) {
      final summary = buckets[i].summary;
      if (summary.pomodoroCount == 0 && summary.focusMinutes == 0) continue;
      final start = buckets[i].start;
      rows.add(
        HistoryRow(
          title: i == 0 ? '本月' : '${start.year}年${start.month}月',
          subtitle: '${summary.activeDays} 天有记录',
          pomodoroCount: summary.pomodoroCount,
          focusMinutes: summary.focusMinutes,
          highlight: i == 0,
          compact: compact,
        ),
      );
    }
    if (rows.isEmpty) return const NoRecords();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact) const UnitsHeader(),
        HistoryCard(children: rows),
      ],
    );
  }
}
