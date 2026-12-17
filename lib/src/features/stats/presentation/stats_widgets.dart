import 'package:flutter/material.dart';

import '../domain/focus_stats_store.dart';
import 'focus_chart.dart';
import 'last_seven_days.dart';

/// 本周那张图 + 它自己的合计。
///
/// 图只有柱度没有刻度，看完只知道「周四比周三多」；标题右侧补上合计和天数，
/// 这一块才回答得了「这周到底做了多少」。
class WeekSection extends StatelessWidget {
  const WeekSection({super.key, required this.store, this.wide = false});

  final FocusStatsStore store;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Days, not minutes: the minutes total already sits in the 本周 card right
    // below, and printing the same 550 twice on one screen is noise.
    final activeDays = lastSevenDaysMinutes(
      store,
      store.today,
    ).where((minutes) => minutes > 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('近 7 天专注', style: theme.textTheme.titleLarge),
            const Spacer(),
            Text(
              '$activeDays/7 天',
              style: theme.textTheme.labelLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: wide
                ? const EdgeInsets.fromLTRB(24, 24, 24, 20)
                : const EdgeInsets.fromLTRB(16, 24, 16, 16),
            child: FocusChart(
              values: lastSevenDaysMinutes(store, store.today),
              labels: lastSevenDaysLabels(store.today),
            ),
          ),
        ),
      ],
    );
  }
}

class StreakHeader extends StatelessWidget {
  const StreakHeader({super.key, required this.store});

  final FocusStatsStore store;

  /// Diameter of the flame. Large enough to be the page's focal point — the
  /// streak is the reason to open this screen, so it should not be a line of
  /// body text.
  static const double _flameSize = 96;

  @override
  Widget build(BuildContext context) {
    final todayStat = store.statForDate(store.today);
    final todayCount = todayStat?.pomodoroCount ?? 0;
    final todayMinutes = todayStat?.focusMinutes ?? 0;

    final streak = store.currentStreak;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // A broken streak is de-emphasised rather than hidden: the number still has
    // to stay legible, it just should not shout while it reads zero.
    final accent = streak > 0 ? scheme.primary : scheme.onSurfaceVariant;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$streak',
                style: theme.textTheme.displayLarge?.copyWith(color: accent),
              ),
              Text(
                '天连胜',
                style: theme.textTheme.titleMedium?.copyWith(color: accent),
              ),
              const SizedBox(height: 8),
              Text(
                '今天 $todayCount 个番茄 · $todayMinutes 分钟',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Icon(Icons.local_fire_department, size: _flameSize, color: accent),
      ],
    );
  }
}

class StatsEmptyState extends StatelessWidget {
  const StatsEmptyState({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (compact) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.insights, size: 24, color: scheme.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(
                '还没有统计，先完成一个专注吧',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.insights, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '还没有统计，先完成一个专注吧',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
