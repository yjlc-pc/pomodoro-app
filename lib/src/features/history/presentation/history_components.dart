import 'package:flutter/material.dart';

import '../../stats/domain/focus_stats_store.dart';

/// Granularity of the list under the totals.
enum HistoryPeriod {
  day('日'),
  week('周'),
  month('月');

  const HistoryPeriod(this.label);

  final String label;
}

/// 累计：多少个番茄、多少小时、记录了多少天。
///
/// 历史页原本没有总数，只有一列一列的数字，读完也不知道「总共投入了多少」。
class HistoryTotalsBar extends StatelessWidget {
  const HistoryTotalsBar({
    super.key,
    required this.store,
    required this.compact,
  });

  final FocusStatsStore store;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final days = store.dailyStats.where((s) => s.pomodoroCount > 0).length;
    final minutes = store.totalFocusMinutes;
    final hours = minutes / 60;

    String duration;
    if (compact) {
      duration = '${hours.toStringAsFixed(hours >= 10 ? 0 : 1)}h';
    } else {
      duration = hours >= 10
          ? '${hours.round()} 小时'
          : '${hours.toStringAsFixed(1)} 小时';
    }

    final stats = [
      ('${store.totalPomodoroCount}', '累计番茄'),
      (duration, '累计时长'),
      ('$days', '有记录天数'),
    ];

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: compact
            ? const EdgeInsets.symmetric(horizontal: 6, vertical: 6)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Row(
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0)
                Container(
                  width: 1,
                  height: compact ? 20 : 32,
                  color: scheme.outlineVariant,
                ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      stats[i].$1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (compact
                                  ? theme.textTheme.titleSmall
                                  : theme.textTheme.headlineSmall)
                              ?.copyWith(color: scheme.primary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      stats[i].$2,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          (compact
                                  ? theme.textTheme.labelSmall
                                  : theme.textTheme.labelMedium)
                              ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class PeriodSwitch extends StatelessWidget {
  const PeriodSwitch({
    super.key,
    required this.period,
    required this.onSelect,
    required this.compact,
  });

  final HistoryPeriod period;
  final ValueChanged<HistoryPeriod> onSelect;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SegmentedButton<HistoryPeriod>(
      segments: [
        for (final option in HistoryPeriod.values)
          ButtonSegment(value: option, label: Text(option.label)),
      ],
      selected: {period},
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: compact ? VisualDensity.compact : null,
        textStyle: Theme.of(context).textTheme.labelLarge,
        selectedBackgroundColor: scheme.secondaryContainer,
        selectedForegroundColor: scheme.onSecondaryContainer,
      ),
      onSelectionChanged: (selection) => onSelect(selection.first),
    );
  }
}

/// 一段记录的一行：左边是什么时候，右边是多少。
class HistoryRow extends StatelessWidget {
  const HistoryRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.pomodoroCount,
    required this.focusMinutes,
    this.highlight = false,
    this.compact = false,
  });

  final String title;
  final String subtitle;
  final int pomodoroCount;
  final int focusMinutes;

  /// 今天 / 本周 / 本月：同一列里唯一需要一眼认出来的那一行。
  final bool highlight;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final titleColor = highlight ? scheme.primary : null;

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Text(
              '$pomodoroCount/$focusMinutes分',
              style: theme.textTheme.labelSmall?.copyWith(
                color: highlight ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          // Plain numbers: the units are printed once in [UnitsHeader], so
          // ninety rows of "N 个 / M 分钟" stop shouting 个 and 分钟 at every
          // line and the digits line up in a column instead.
          SizedBox(
            width: 44,
            child: Text(
              '$pomodoroCount',
              textAlign: TextAlign.end,
              style: theme.textTheme.titleSmall?.copyWith(
                color: highlight ? scheme.primary : null,
              ),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 56,
            child: Text(
              '$focusMinutes',
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「番茄 / 分钟」表头：两列的单位只说一次，数字自己对齐。
class UnitsHeader extends StatelessWidget {
  const UnitsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      child: Row(
        children: [
          const Spacer(),
          SizedBox(
            width: 44,
            child: Text('番茄', textAlign: TextAlign.end, style: style),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 56,
            child: Text('分钟', textAlign: TextAlign.end, style: style),
          ),
        ],
      ),
    );
  }
}

/// 行与行之间的分隔线 + 卡片容器。
class HistoryCard extends StatelessWidget {
  const HistoryCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 16, endIndent: 16),
            children[i],
          ],
        ],
      ),
    );
  }
}

class NoRecords extends StatelessWidget {
  const NoRecords({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Text(
          '这一段还没有记录',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

/// 空状态占位
class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key, this.compact = false});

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
              Icon(Icons.history, size: 24, color: scheme.onSurfaceVariant),
              const SizedBox(height: 8),
              Text(
                '还没有历史记录，先完成一个专注吧',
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
          Icon(Icons.history, size: 48, color: scheme.onSurfaceVariant),
          const SizedBox(height: 16),
          Text(
            '还没有历史记录，先完成一个专注吧',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
