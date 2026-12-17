import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/timer/domain/pomodoro_timer.dart';

/// Announces a phase change with a SnackBar.
///
/// The chime covers users who are looking at the app; this covers the ones who
/// are not — the countdown runs on the timer page's own ticker, and when the
/// user is on another page the only sign of it finishing is this bar.
class PhaseAnnouncer extends StatefulWidget {
  const PhaseAnnouncer({super.key});

  @override
  State<PhaseAnnouncer> createState() => _PhaseAnnouncerState();
}

class _PhaseAnnouncerState extends State<PhaseAnnouncer> {
  PomodoroPhase? _previous;

  /// Held as a field because [dispose] may not look up ancestors: by then the
  /// element is deactivated and `context.read` throws.
  PomodoroTimer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final timer = context.read<PomodoroTimer>();
    if (identical(timer, _timer)) return;
    _timer?.removeListener(_onTimerChanged);
    _timer = timer;
    _previous = timer.phase;
    timer.addListener(_onTimerChanged);
  }

  @override
  void dispose() {
    _timer?.removeListener(_onTimerChanged);
    super.dispose();
  }

  void _onTimerChanged() {
    final timer = _timer;
    if (timer == null) return;
    final phase = timer.phase;
    final previous = _previous;
    _previous = phase;
    // Nothing to announce on the first tick: that is just the initial state.
    if (previous == null || previous == phase) return;
    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('${phase.label} · ${timer.formattedTime}'),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
