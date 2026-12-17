/// The current phase of the Pomodoro cycle.
enum PomodoroPhase { focus, shortBreak, longBreak }

extension PomodoroPhaseX on PomodoroPhase {
  String get label => switch (this) {
    PomodoroPhase.focus => '专注',
    PomodoroPhase.shortBreak => '短休息',
    PomodoroPhase.longBreak => '长休息',
  };

  String get title => switch (this) {
    PomodoroPhase.focus => '保持专注',
    PomodoroPhase.shortBreak => '休息一下',
    PomodoroPhase.longBreak => '该休息了',
  };
}
