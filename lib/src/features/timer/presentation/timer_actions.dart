import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';

import '../domain/pomodoro_timer.dart';

/// Resets the current phase, asking first when that would throw away work.
///
/// "Reset" and the phase switcher both discard time, but only the switcher used
/// to ask — so a stray click on the replay icon (or the R key) silently ended a
/// half-finished focus. Idle or paused is still one click: there is nothing to
/// lose.
Future<void> resetTimerWithConfirm(BuildContext context) async {
  final timer = context.read<PomodoroTimer>();
  if (!timer.running) {
    timer.reset();
    return;
  }

  final left = timer.formattedTime;
  final l10n = AppLocalizations.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(l10n.discardRoundTitle),
      content: Text(l10n.discardRoundBody(left)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(l10n.keepFocusing),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(l10n.discard),
        ),
      ],
    ),
  );
  if (confirmed == true) timer.reset();
}

/// Whether [todoId] is already the subject of the session in flight (running or
/// paused partway).
///
/// Both entry points — the todo page and the timer sidebar — need this: tapping
/// the mark of the session you are already in means "take me there", and it used
/// to answer with an error snackbar instead.
bool isFocusingOn(PomodoroTimer timer, String todoId) =>
    timer.linkedTodoId == todoId &&
    (timer.running || timer.remaining < timer.phaseDuration);
