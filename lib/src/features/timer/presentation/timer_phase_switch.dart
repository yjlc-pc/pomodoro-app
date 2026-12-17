import 'package:flutter/material.dart';

import '../domain/pomodoro_timer.dart';

/// 专注 / 短休 / 长休, selectable directly.
///
/// [PomodoroTimer.skip] only walks the cycle in order, so "give me a long break
/// now" or "I'm done resting, back to focus" took two or three taps of a button
/// that never said where it would land. This is that control, in the open and
/// labelled — and it doubles as the answer to "which mode am I in".
class TimerPhaseSwitch extends StatelessWidget {
  const TimerPhaseSwitch({
    super.key,
    required this.phase,
    required this.onSelect,
  });

  final PomodoroPhase phase;
  final ValueChanged<PomodoroPhase> onSelect;

  /// Two characters each: the long-cycle words ("短休息") make the control wider
  /// than the ring on a phone.
  static String _short(PomodoroPhase phase) => switch (phase) {
    PomodoroPhase.focus => '专注',
    PomodoroPhase.shortBreak => '短休',
    PomodoroPhase.longBreak => '长休',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SegmentedButton<PomodoroPhase>(
      segments: [
        for (final option in PomodoroPhase.values)
          ButtonSegment(
            value: option,
            label: Text(_short(option)),
            tooltip: option.label,
          ),
      ],
      selected: {phase},
      showSelectedIcon: false,
      style: SegmentedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        textStyle: Theme.of(context).textTheme.labelLarge,
        selectedBackgroundColor: scheme.secondaryContainer,
        selectedForegroundColor: scheme.onSecondaryContainer,
      ),
      onSelectionChanged: (selection) => onSelect(selection.first),
    );
  }
}
