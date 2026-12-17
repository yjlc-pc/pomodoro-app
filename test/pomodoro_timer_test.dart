import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';

/// One 25/5/15/4 cycle on an injected clock, so every expectation is exact.
void main() {
  late DateTime now;
  DateTime clock() => now;

  const baseSettings = PomodoroSettings(
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    sessionsBeforeLongBreak: 4,
  );

  setUp(() {
    now = DateTime(2024, 1, 1, 12, 0, 0);
  });

  PomodoroTimer make([PomodoroSettings settings = baseSettings]) =>
      PomodoroTimer(settings, clock: clock);

  /// Move the clock and run one tick, the way the periodic ticker does.
  void advance(PomodoroTimer t, Duration by) {
    now = now.add(by);
    t.tick();
  }

  test('starts in the focus phase, full, stopped', () {
    final t = make();
    expect(t.phase, PomodoroPhase.focus);
    expect(t.remaining, const Duration(minutes: 25));
    expect(t.formattedTime, '25:00');
    expect(t.running, isFalse);
    expect(t.remainingFraction, 1.0);
    expect(t.progress, 0);
  });

  test('ticks down; progress is the complement of remainingFraction', () {
    final t = make();
    t.start();
    expect(t.running, isTrue);

    advance(t, const Duration(seconds: 10));
    expect(t.remaining, const Duration(minutes: 24, seconds: 50));
    expect(t.formattedTime, '24:50');
    expect(t.progress, greaterThan(0));
    expect(t.progress, lessThan(1));
    expect(t.remainingFraction + t.progress, closeTo(1.0, 1e-9));

    var previous = t.remainingFraction;
    for (var i = 0; i < 4; i++) {
      advance(t, const Duration(minutes: 4));
      expect(t.remainingFraction, lessThan(previous));
      previous = t.remainingFraction;
    }
  });

  test('pause freezes the countdown, reset restores it', () {
    final t = make();
    t.start();
    advance(t, const Duration(seconds: 30));
    t.pause();
    final frozen = t.remaining;
    advance(t, const Duration(seconds: 10));
    expect(t.remaining, frozen);
    expect(t.running, isFalse);

    t.reset();
    expect(t.remaining, const Duration(minutes: 25));
    expect(t.remainingFraction, 1.0);
  });

  test(
    'completing focus advances to the short break and counts the session',
    () {
      final t = make();
      t.start();
      advance(t, const Duration(minutes: 25));

      expect(t.phase, PomodoroPhase.shortBreak);
      expect(t.completedFocusSessions, 1);
      expect(t.remaining, const Duration(minutes: 5));
      // The phase that just finished refills the ring: 0.0 is never observable
      // for a frame, the ring resets with the phase instead of lingering empty.
      expect(t.remainingFraction, 1.0);
    },
  );

  test('the fourth focus of a cycle earns the long break', () {
    final t = make();
    for (var i = 0; i < baseSettings.sessionsBeforeLongBreak - 1; i++) {
      t.start();
      advance(t, const Duration(minutes: 25));
      t.start();
      advance(t, const Duration(minutes: 5));
    }
    expect(t.completedFocusSessions, 3);

    t.start();
    advance(t, const Duration(minutes: 25));
    expect(t.completedFocusSessions, 4);
    expect(t.phase, PomodoroPhase.longBreak);
    expect(t.remaining, const Duration(minutes: 15));
  });

  test('autoStartBreaks and autoStartFocus chain the phases', () {
    final t = make(
      const PomodoroSettings(autoStartBreaks: true, autoStartFocus: true),
    );
    t.start();
    advance(t, const Duration(minutes: 25));
    expect(t.phase, PomodoroPhase.shortBreak);
    expect(t.running, isTrue);

    advance(t, const Duration(minutes: 5));
    expect(t.phase, PomodoroPhase.focus);
    expect(t.running, isTrue);
  });

  test('skip ends the phase early without counting the session', () {
    final t = make();
    t.skip();
    expect(t.phase, PomodoroPhase.shortBreak);
    expect(t.completedFocusSessions, 0);
    expect(t.running, isFalse);

    // A skipped focus still ends the phase, so autoStartBreaks applies.
    final auto = make(const PomodoroSettings(autoStartBreaks: true));
    auto.skip();
    expect(auto.phase, PomodoroPhase.shortBreak);
    expect(auto.running, isTrue);
  });

  test('a listener observes the phase change even without autoStart', () {
    final t = make();
    final phases = <PomodoroPhase>[];
    t.addListener(() => phases.add(t.phase));
    t.start();
    advance(t, const Duration(minutes: 25));
    expect(
      phases.last,
      PomodoroPhase.shortBreak,
      reason: 'a listener (the UI) must observe the phase change',
    );
  });

  test('onFocusCompleted fires once per natural focus completion only', () {
    // Skipping or resetting a focus is not completing it.
    for (final interrupt in <void Function(PomodoroTimer)>[
      (t) => t.skip(),
      (t) {
        t.start();
        t.reset();
      },
    ]) {
      final interrupted = make();
      var called = false;
      interrupted.onFocusCompleted = (_) => called = true;
      interrupt(interrupted);
      expect(called, isFalse);
    }

    final t = make();
    final completed = <Duration>[];
    t.onFocusCompleted = completed.add;
    t.start();
    advance(t, const Duration(minutes: 25));
    expect(completed, const [Duration(minutes: 25)]);

    // The break that follows must not report a focus completion.
    t.start();
    advance(t, const Duration(minutes: 5));
    expect(t.phase, PomodoroPhase.focus);
    expect(completed, hasLength(1));
  });

  test(
    'onPhaseChanged fires on completion and skip, never on reset or pause',
    () {
      final t = make();
      final phases = <PomodoroPhase>[];
      t.onPhaseChanged = phases.add;

      t.start();
      t.pause();
      t.reset();
      expect(phases, isEmpty);

      t.start();
      advance(t, const Duration(minutes: 25));
      t.skip();
      expect(phases, [PomodoroPhase.shortBreak, PomodoroPhase.focus]);
    },
  );

  test('exactly one long break per cycle, on the last transition', () {
    final t = make();
    final phases = <PomodoroPhase>[];
    t.onPhaseChanged = phases.add;

    for (var i = 0; i < baseSettings.sessionsBeforeLongBreak - 1; i++) {
      t.start();
      advance(t, const Duration(minutes: 25));
      t.start();
      advance(t, const Duration(minutes: 5));
    }
    t.start();
    advance(t, const Duration(minutes: 25));

    expect(phases.last, PomodoroPhase.longBreak);
    expect(phases.where((p) => p == PomodoroPhase.longBreak), hasLength(1));
    expect(phases.where((p) => p == PomodoroPhase.shortBreak), hasLength(3));
  });

  test('applySettings leaves a running session alone, resets a paused one', () {
    final t = make();
    t.start();
    advance(t, const Duration(minutes: 2));

    t.applySettings(const PomodoroSettings(focusMinutes: 50));
    expect(t.phase, PomodoroPhase.focus);
    expect(
      t.running,
      isTrue,
      reason: 'applySettings must not interrupt a running session',
    );
    expect(t.remaining, const Duration(minutes: 23));

    t.pause();
    t.applySettings(const PomodoroSettings(focusMinutes: 50));
    expect(t.remaining, const Duration(minutes: 50));
    expect(t.running, isFalse);
  });
}
