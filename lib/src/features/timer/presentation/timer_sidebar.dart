import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../todos/presentation/quick_add_todo.dart';
import '../../todos/presentation/todo_panel.dart';
import '../domain/pomodoro_timer.dart';
import 'timer_actions.dart';

/// The wide layout's right-hand list: quick-add on top, pending todos below.
class TimerTodoSidebar extends StatelessWidget {
  const TimerTodoSidebar({super.key});

  /// Runs a focus on [todoId] straight from the sidebar.
  ///
  /// There is nowhere to navigate to — the timer is already on screen — so this
  /// only has to make sure the phase is focus and the session carries the link.
  void _startFocus(BuildContext context, String todoId) {
    final timer = context.read<PomodoroTimer>();
    // The mark on the session already in flight is a state, not a second
    // start: on this page a tap on it has nothing to do.
    if (isFocusingOn(timer, todoId)) return;
    if (timer.running) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).alreadyFocusing)),
        );
      return;
    }
    if (timer.phase != PomodoroPhase.focus) {
      timer.switchTo(PomodoroPhase.focus);
    }
    timer.linkTodo(todoId);
    timer.start();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Read, not watch: this sidebar is rebuilt by the page on every tick
    // anyway, so watching here only added a second rebuild per frame.
    final timer = context.read<PomodoroTimer>();
    return Container(
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: scheme.outlineVariant, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              AppLocalizations.of(context).todoHeading,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: QuickAddTodo(),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: [
                TodoPanel(
                  wide: false,
                  pendingOnly: true,
                  compactDone: true,
                  bottomInset: 0,
                  focusingId: timer.linkedTodoId,
                  focusingPaused:
                      !timer.running && timer.remaining < timer.phaseDuration,
                  onStartFocus: (id) => _startFocus(context, id),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
