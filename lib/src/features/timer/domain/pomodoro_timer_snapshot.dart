import 'pomodoro_phase.dart';

/// Serialisable snapshot of the timer used to keep a session alive across
/// Android process death / background restarts.
///
/// When running, [endAtEpochMs] is the wall-clock deadline so the remaining
/// time can be recomputed on resume instead of trusting a tick counter.
class PomodoroTimerSnapshot {
  const PomodoroTimerSnapshot({
    required this.phase,
    required this.remainingMs,
    required this.phaseDurationMs,
    required this.running,
    required this.endAtEpochMs,
    required this.completedFocusSessions,
    required this.isLongBreakDue,
    required this.linkedTodoId,
  });

  final PomodoroPhase phase;
  final int remainingMs;
  final int phaseDurationMs;
  final bool running;
  final int? endAtEpochMs;
  final int completedFocusSessions;
  final bool isLongBreakDue;
  final String? linkedTodoId;

  Map<String, Object?> toJson() => {
    'phase': phase.name,
    'remainingMs': remainingMs,
    'phaseDurationMs': phaseDurationMs,
    'running': running,
    'endAtEpochMs': endAtEpochMs,
    'completedFocusSessions': completedFocusSessions,
    'isLongBreakDue': isLongBreakDue,
    'linkedTodoId': linkedTodoId,
  };

  static PomodoroTimerSnapshot? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final phaseName = raw['phase'];
    final phase = PomodoroPhase.values
        .where((p) => p.name == phaseName)
        .firstOrNull;
    if (phase == null) return null;
    final remaining = raw['remainingMs'];
    final duration = raw['phaseDurationMs'];
    if (remaining is! num || duration is! num) return null;
    return PomodoroTimerSnapshot(
      phase: phase,
      remainingMs: remaining.toInt(),
      phaseDurationMs: duration.toInt(),
      running: raw['running'] == true,
      endAtEpochMs: (raw['endAtEpochMs'] as num?)?.toInt(),
      completedFocusSessions:
          (raw['completedFocusSessions'] as num?)?.toInt() ?? 0,
      isLongBreakDue: raw['isLongBreakDue'] == true,
      linkedTodoId: raw['linkedTodoId'] as String?,
    );
  }
}
