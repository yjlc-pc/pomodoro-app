import 'package:flutter/material.dart';

import '../domain/pomodoro_timer.dart';

/// Semantic color role for a phase, so the ring, the main action and the
/// session dots all speak the same language: focus is the brand red, breaks are
/// the app's other two seeded accents. All three come from [ColorScheme] — no
/// hand-picked hex — so they stay legible in both light and dark.
Color phaseColor(ColorScheme scheme, PomodoroPhase phase) => switch (phase) {
  PomodoroPhase.focus => scheme.primary,
  PomodoroPhase.shortBreak => scheme.tertiary,
  PomodoroPhase.longBreak => scheme.secondary,
};
