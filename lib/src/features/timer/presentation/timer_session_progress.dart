import 'package:flutter/material.dart';

import '../domain/pomodoro_timer.dart';

/// "本轮 2/4" — how far into the cycle this session is.
///
/// It used to be four dots plus the same number spelled out, which said one
/// thing twice. The text stays because it is the only form that survives a
/// glance ("is this the 2nd or the 3rd?"), and the dots go.
class TimerSessionProgress extends StatelessWidget {
  const TimerSessionProgress({
    super.key,
    required this.completed,
    required this.total,
    required this.phase,
  });

  final int completed;
  final int total;
  final PomodoroPhase phase;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // The long break that closes a round is the fourth reward, not a reset:
    // modulo showed 0/4 there, right after finishing all four.
    final done = phase == PomodoroPhase.longBreak
        ? total
        : (total <= 0 ? 0 : completed % total);
    return Text(
      '本轮 $done/$total',
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
    );
  }
}
