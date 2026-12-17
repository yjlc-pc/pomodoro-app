import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../todos/presentation/start_todo_sheet.dart';
import '../domain/pomodoro_timer.dart';
import 'timer_actions.dart';
import 'timer_controls.dart';
import 'timer_phase_color.dart';
import 'timer_phase_switch.dart';
import 'timer_ring.dart';
import 'timer_session_progress.dart';
import 'timer_todo_link_chip.dart';

/// Everything between the app bar and the window edge, in one column.
///
/// Order is the reading order of the question the page answers: which mode am
/// I in → how long is left → how far into the cycle → what am I working on →
/// start.
class TimerHero extends StatelessWidget {
  const TimerHero({
    super.key,
    required this.timer,
    required this.linkedTitle,
    required this.hasPendingTodos,
    required this.ringSize,
  });

  final PomodoroTimer timer;
  final String? linkedTitle;
  final bool hasPendingTodos;
  final double ringSize;

  /// Picks a ring diameter that fills the available box without crowding it.
  ///
  /// The ring is a square, so both axes cap it; [kMaxRingSize] keeps it from
  /// ballooning on a large monitor, and the floor keeps it legible on a short
  /// window.
  static const double kMaxRingSize = 400;
  static const double kMinRingSize = 200;

  static double ringSizeFor(double availableHeight, double availableWidth) {
    // Everything that is not the ring: the phase switch, the cycle indicator,
    // the todo chip, the button block and the gaps between them.
    const chrome = 280.0;
    final byHeight = availableHeight - chrome;
    final size = byHeight < availableWidth ? byHeight : availableWidth;
    return size.clamp(kMinRingSize, kMaxRingSize);
  }

  /// 环里那行小字。
  ///
  /// 45 秒一换，两档严格交替：先报「HH:mm 结束」（这一页最该常看到的信息），
  /// 再轮一句鼓励。用「已经走了多久」取桶，所以不需要额外的 Timer。未开始时也
  /// 报结束时刻，暂停时固定显示「已暂停」——一个过期的时刻停在那儿比不显示更糟。
  static String ringCaption(PomodoroTimer timer) {
    const cheersFocus = ['先做五分钟', '只做这一件事', '别切窗口', '保持节奏'];
    const cheersBreak = ['起来走两步', '看看远处', '喝口水', '伸个懒腰'];
    final cheers = timer.phase == PomodoroPhase.focus
        ? cheersFocus
        : cheersBreak;

    if (!timer.running && timer.remaining < timer.phaseDuration) {
      return '已暂停';
    }

    final idle = !timer.running && timer.remaining >= timer.phaseDuration;
    final bucket = (timer.phaseDuration - timer.remaining).inSeconds ~/ 45;
    if (bucket.isEven) {
      final end = timer.now.add(timer.remaining);
      final hh = end.hour.toString().padLeft(2, '0');
      final mm = end.minute.toString().padLeft(2, '0');
      // Idle nothing is ticking, so the clock is right only at the moment it
      // is drawn — "约" keeps it from reading as a promise.
      return idle ? '约 $hh:$mm 结束' : '$hh:$mm 结束';
    }
    return cheers[(bucket ~/ 2) % cheers.length];
  }

  /// The primary action: start, resume, or pause.
  ///
  /// It used to open a "which todo?" sheet first, which put a modal in front of
  /// the one thing this app is for. Linking moved to the chip above the button;
  /// the countdown starts at once.
  void _handleStartPressed(BuildContext context) {
    final timer = context.read<PomodoroTimer>();
    if (timer.running) {
      timer.pause();
      return;
    }
    timer.start();
  }

  /// Opens the todo picker behind the "关联待办" chip.
  Future<void> _pickTodo(BuildContext context) async {
    final timer = context.read<PomodoroTimer>();
    final choice = await showModalBottomSheet<StartTodoChoice>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const StartTodoSheet(),
    );
    if (choice == null) return;
    timer.linkTodo(choice is StartWithTodo ? choice.id : null);
  }

  /// Switches phase straight from the segmented control.
  ///
  /// A running session is never discarded silently: the switch asks first,
  /// because it throws away the time already counted.
  Future<void> _selectPhase(BuildContext context, PomodoroPhase phase) async {
    final timer = context.read<PomodoroTimer>();
    if (phase == timer.phase) return;
    if (timer.running) {
      final l10n = AppLocalizations.of(context);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(l10n.switchPhaseTitle(phase.label)),
          content: Text(l10n.switchPhaseBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.switchAction),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    timer.switchTo(phase);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TimerPhaseSwitch(
          phase: timer.phase,
          onSelect: (phase) => _selectPhase(context, phase),
        ),
        const SizedBox(height: 20),
        TimerRing(
          size: ringSize,
          remainingFraction: timer.remainingFraction,
          progressColor: phaseColor(Theme.of(context).colorScheme, timer.phase),
          durationLabel: timer.formattedTime,
          phaseLabel: ringCaption(timer),
        ),
        const SizedBox(height: 20),
        TimerSessionProgress(
          completed: timer.completedFocusSessions,
          total: timer.settings.sessionsBeforeLongBreak,
          phase: timer.phase,
        ),
        const SizedBox(height: 20),
        // Only when there is something to link to, or something already
        // linked: an empty picker is a dead end, not an affordance.
        if (timer.phase == PomodoroPhase.focus &&
            (linkedTitle != null || hasPendingTodos)) ...[
          TimerTodoLinkChip(
            title: linkedTitle,
            onTap: () => _pickTodo(context),
            onClear: () => context.read<PomodoroTimer>().linkTodo(null),
          ),
          const SizedBox(height: 16),
        ],
        TimerControls(
          timer: timer,
          onStart: () => _handleStartPressed(context),
          onReset: () => resetTimerWithConfirm(context),
        ),
      ],
    );
  }
}
