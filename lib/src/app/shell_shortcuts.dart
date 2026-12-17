import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../features/timer/domain/pomodoro_timer.dart';
import '../features/timer/presentation/timer_actions.dart';

/// Desktop keyboard shortcuts for the one action the app exists for.
///
/// Only while the timer page is showing, and never while a text field has
/// focus — otherwise Space typed into a todo title would start a session.
bool handleShellShortcut(
  KeyEvent event, {
  required BuildContext context,
  required int index,
  required bool mounted,
}) {
  if (event is! KeyDownEvent) return false;
  if (index != 0 || !mounted) return false;
  // A dialog, a sheet or the settings page is a route of its own: while one
  // is on top, Space belongs to its buttons and R/S must not reach the timer
  // behind it.
  if (ModalRoute.of(context)?.isCurrent != true) return false;
  if (FocusManager.instance.primaryFocus?.context?.widget is EditableText) {
    return false;
  }
  final timer = Provider.of<PomodoroTimer>(context, listen: false);
  switch (event.logicalKey) {
    case LogicalKeyboardKey.space:
      timer.running ? timer.pause() : timer.start();
      return true;
    case LogicalKeyboardKey.keyR:
      // Same confirmation path as the replay button: one stray R must not
      // silently bin a session.
      unawaited(resetTimerWithConfirm(context));
      return true;
    case LogicalKeyboardKey.keyS:
      timer.skip();
      return true;
    default:
      return false;
  }
}
