import 'package:flutter/foundation.dart';

/// A single day's aggregate of naturally-completed focus sessions.
///
/// [date] is normalized to midnight (local). One [DailyStat] exists per day
/// that had at least one completed focus; empty days are simply absent.
@immutable
class DailyStat {
  const DailyStat({
    required this.date,
    required this.pomodoroCount,
    required this.focusMinutes,
  });

  /// The day this stat belongs to, normalized to midnight (local).
  final DateTime date;

  /// Number of naturally-completed focus sessions that day.
  final int pomodoroCount;

  /// Total focused minutes that day.
  final int focusMinutes;
}

/// Aggregate of completed focus sessions over a period (week / month).
@immutable
class PeriodSummary {
  const PeriodSummary({
    required this.pomodoroCount,
    required this.focusMinutes,
    this.activeDays = 0,
  });

  const PeriodSummary.empty()
    : pomodoroCount = 0,
      focusMinutes = 0,
      activeDays = 0;

  final int pomodoroCount;
  final int focusMinutes;

  /// 这段区间里真正有专注的天数。
  ///
  /// 不是区间长度：本月才过了 3 天，就只有 3。历史页的月度汇总用它说
  /// 「N 天有记录」，以前那里错误地印成了番茄数。
  final int activeDays;
}

/// A [PeriodSummary] together with the calendar period it covers.
@immutable
class PeriodAggregate {
  const PeriodAggregate({required this.start, required this.summary});

  /// First day of the covered period, at local midnight. For a weekly
  /// aggregate this is always the Monday of that week.
  final DateTime start;

  final PeriodSummary summary;
}
