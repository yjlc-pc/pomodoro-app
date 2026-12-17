import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../l10n/app_localizations.dart';
import '../domain/pomodoro_timer.dart';

class TimerControls extends StatelessWidget {
  const TimerControls({
    super.key,
    required this.timer,
    required this.onStart,
    required this.onReset,
  });

  final PomodoroTimer timer;
  final VoidCallback onStart;

  /// Confirm-and-reset while running, plain reset otherwise.
  final VoidCallback onReset;

  /// The button says what it will do: a fresh run starts a focus or a break,
  /// a paused one continues, a running one pauses.
  String _label(AppLocalizations l10n) {
    if (timer.running) return l10n.pause;
    final partway = timer.remaining < timer.phaseDuration;
    if (partway) return l10n.resume;
    return timer.phase == PomodoroPhase.focus
        ? l10n.startFocus
        : l10n.startBreak;
  }

  IconData get _icon => timer.running ? Icons.pause : Icons.play_arrow;

  /// [MainShell] binds Space on desktop; do not advertise it where there is no
  /// keyboard.
  static bool get _showsShortcut =>
      defaultTargetPlatform == TargetPlatform.linux ||
      defaultTargetPlatform == TargetPlatform.macOS ||
      defaultTargetPlatform == TargetPlatform.windows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final label = _label(l10n);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The shortcut hint rides on the button instead of adding a line of
        // its own under the controls.
        Tooltip(
          message: _showsShortcut ? '$label (Space)' : label,
          child: FilledButton.icon(
            onPressed: onStart,
            icon: Icon(_icon),
            label: Text(label),
            style: FilledButton.styleFrom(
              minimumSize: const Size(220, 56),
              textStyle: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              tooltip: timer.running ? '重置（本轮作废）' : '重置本轮',
              icon: const Icon(Icons.replay),
              onPressed: onReset,
            ),
            const SizedBox(width: 16),
            IconButton.filledTonal(
              tooltip:
                  '跳过，不记入统计，进入'
                  '${timer.phase == PomodoroPhase.focus ? '休息' : '专注'}',
              icon: const Icon(Icons.skip_next),
              onPressed: timer.skip,
            ),
          ],
        ),
      ],
    );
  }
}
