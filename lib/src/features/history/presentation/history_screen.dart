import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/breakpoints.dart';
import '../../stats/domain/focus_stats_store.dart';
import 'history_components.dart';
import 'history_lists.dart';

/// 历史页：按日/周/月查看专注记录。
///
/// 之前这一页把日、周、月三段全部竖着排开，28 行同构的记录堆成一堵墙：想找
/// 「上周怎么样」得滚过整年的每日记录。现在顶部是累计概览，下面用分段控件
/// 选择粒度，一次只看一段。
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryPeriod _period = HistoryPeriod.day;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FocusStatsStore>();

    return LayoutBuilder(
      builder: (context, constraints) {
        // ~124dp of content width: no room for an app bar or ListTiles.
        final isWrist = useWristLayout(constraints.maxWidth);

        return Scaffold(
          appBar: isWrist ? null : AppBar(title: const Text('历史')),
          body: SafeArea(
            child: store.totalPomodoroCount == 0
                ? HistoryEmptyState(compact: isWrist)
                : isWrist
                ? _buildList(context, store, compact: true)
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: _buildList(context, store, compact: false),
                    ),
                  ),
          ),
        );
      },
    );
  }

  Widget _buildList(
    BuildContext context,
    FocusStatsStore store, {
    required bool compact,
  }) {
    return ListView(
      padding: compact
          ? const EdgeInsets.fromLTRB(6, 4, 6, 8)
          : const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        HistoryTotalsBar(store: store, compact: compact),
        SizedBox(height: compact ? 6 : 16),
        PeriodSwitch(
          period: _period,
          compact: compact,
          onSelect: (period) => setState(() => _period = period),
        ),
        SizedBox(height: compact ? 6 : 12),
        switch (_period) {
          HistoryPeriod.day => DailyHistoryList(store: store, compact: compact),
          HistoryPeriod.week => WeeklyHistoryList(
            store: store,
            compact: compact,
          ),
          HistoryPeriod.month => MonthlyHistoryList(
            store: store,
            compact: compact,
          ),
        },
      ],
    );
  }
}
