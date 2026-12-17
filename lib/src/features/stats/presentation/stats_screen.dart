import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/breakpoints.dart';
import '../domain/focus_stats_store.dart';
import 'focus_chart.dart';
import 'last_seven_days.dart';
import 'stats_summary.dart';
import 'stats_widgets.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<FocusStatsStore>();

    return LayoutBuilder(
      builder: (context, constraints) {
        // 124dp of content width (160 - 36 icon rail) is well below the wrist
        // boundary, so the page drops its app bar and shrinks the layout.
        final isWrist = useWristLayout(constraints.maxWidth);

        return Scaffold(
          appBar: isWrist ? null : AppBar(title: const Text('统计')),
          body: SafeArea(
            child: isWrist
                ? store.totalPomodoroCount == 0
                      ? const StatsEmptyState(compact: true)
                      : _buildWrist(context, store)
                // Non-wrist keeps the original builder inside SafeArea so the
                // compact/wide decision sees exactly the same constraints.
                : LayoutBuilder(
                    builder: (context, constraints) {
                      if (store.totalPomodoroCount == 0) {
                        return const StatsEmptyState();
                      }
                      // Medium window and up: 24 margins in a 720dp column.
                      final wide =
                          !kCompactMode &&
                          constraints.maxWidth >= kCompactBreakpoint;
                      if (!wide) {
                        return _buildNarrow(context, store);
                      }
                      return _buildWide(context, store);
                    },
                  ),
          ),
        );
      },
    );
  }

  Widget _buildWrist(BuildContext context, FocusStatsStore store) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final todayStat = store.statForDate(store.today);
    final todayCount = todayStat?.pomodoroCount ?? 0;
    final todayMinutes = todayStat?.focusMinutes ?? 0;

    final streak = store.currentStreak;
    final accent = streak > 0 ? scheme.primary : scheme.onSurfaceVariant;

    return ListView(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
      children: [
        Row(
          children: [
            Icon(Icons.local_fire_department, size: 32, color: accent),
            const SizedBox(width: 6),
            Text(
              '$streak',
              style: textTheme.titleLarge?.copyWith(color: accent),
            ),
            const SizedBox(width: 2),
            Flexible(
              child: Text(
                '天连胜',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(color: accent),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          '今天 $todayCount 个 · $todayMinutes 分钟',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Text('本周', style: textTheme.labelSmall),
        const SizedBox(height: 2),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: FocusChart(
              values: lastSevenDaysMinutes(store, store.today),
              labels: lastSevenDaysLabels(store.today),
              height: 100,
              barWidth: 8,
            ),
          ),
        ),
        const SizedBox(height: 8),
        StatsSummary(store: store, vertical: true),
      ],
    );
  }

  Widget _buildNarrow(BuildContext context, FocusStatsStore store) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        StreakHeader(store: store),
        const SizedBox(height: 24),
        WeekSection(store: store),
        const SizedBox(height: 24),
        StatsSummary(store: store),
      ],
    );
  }

  Widget _buildWide(BuildContext context, FocusStatsStore store) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            StreakHeader(store: store),
            const SizedBox(height: 32),
            WeekSection(store: store, wide: true),
            const SizedBox(height: 32),
            StatsSummary(store: store),
          ],
        ),
      ),
    );
  }
}
