import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/layout/breakpoints.dart';
import '../../music/presentation/music_button.dart';
import '../../todos/domain/todo_store.dart';
import '../domain/pomodoro_timer.dart';
import 'timer_actions.dart';
import 'timer_hero.dart';
import 'timer_phase_color.dart';
import 'timer_ring.dart';
import 'timer_sidebar.dart';

class TimerScreen extends StatelessWidget {
  const TimerScreen({super.key, required this.onOpenSettings});

  final VoidCallback onOpenSettings;

  /// The primary action: start, resume, or pause.
  void _handleStartPressed(BuildContext context) {
    final timer = context.read<PomodoroTimer>();
    if (timer.running) {
      timer.pause();
      return;
    }
    timer.start();
  }

  @override
  Widget build(BuildContext context) {
    final timer = context.watch<PomodoroTimer>();
    final todoStore = context.watch<TodoStore>();
    final hasPendingTodos = todoStore.items.any((item) => !item.done);
    final linked = timer.linkedTodoId;
    String? linkedTitle;
    if (linked != null) {
      for (final item in todoStore.items) {
        if (item.id == linked) {
          linkedTitle = item.title;
          break;
        }
      }
    }

    // The app bar is width-dependent, so the LayoutBuilder has to sit above the
    // Scaffold: a 56dp toolbar on a 160dp watch face would leave the ring
    // nothing, and the shell's 36dp rail already carries the navigation.
    final l10n = AppLocalizations.of(context);
    return LayoutBuilder(
      builder: (context, outer) {
        final isWrist = useWristLayout(outer.maxWidth);
        return Scaffold(
          appBar: isWrist
              ? null
              : AppBar(
                  title: Text(l10n.appTitle),
                  actions: [
                    // Stays in the toolbar through every phase. Hiding it on a
                    // break made the icon appear and vanish at each transition.
                    MusicButton(onOpenSettings: onOpenSettings),
                    // At rail widths the gear lives at the bottom of the rail,
                    // where it is reachable from every page; repeating it in
                    // the toolbar would be two triggers for one destination.
                    // Window width, not page width: once the rail appears the
                    // page is 81dp narrower, so the page's own width would put
                    // two gears on screen between 840 and 921.
                    if (MediaQuery.sizeOf(context).width < kExpandedBreakpoint)
                      IconButton(
                        tooltip: l10n.settings,
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: onOpenSettings,
                      ),
                  ],
                ),
          body: SafeArea(
            child: isWrist
                ? _buildWrist(context, timer)
                : LayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.maxWidth;
                      if (width >= kExpandedBreakpoint) {
                        return _buildWide(
                          context,
                          timer,
                          linkedTitle,
                          hasPendingTodos: hasPendingTodos,
                        );
                      }
                      return _buildCentered(
                        context,
                        timer,
                        linkedTitle,
                        medium: width >= kCompactBreakpoint,
                        hasPendingTodos: hasPendingTodos,
                      );
                    },
                  ),
          ),
        );
      },
    );
  }

  /// The ~124×160dp watch face: ring, a 24dp settings gear, one control row.
  ///
  /// No scroll view and no app bar — the 44dp control row plus the ring *is*
  /// the budget. Anything that would need its own vertical space (linked-todo
  /// banner, session dots, audio controls) stays off this layout rather than
  /// pushing the row past the bottom edge.
  Widget _buildWrist(BuildContext context, PomodoroTimer timer) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Center(
                child: TimerRing(
                  size: 104,
                  remainingFraction: timer.remainingFraction,
                  progressColor: phaseColor(scheme, timer.phase),
                  durationLabel: timer.formattedTime,
                  phaseLabel: timer.phase.title,
                ),
              ),
              Positioned(
                // The watch's top-right corner is a touch dead zone
                // (camera/cutout): the MMI touch test leaves that block
                // untouchable. Keep the gear below it so it can be tapped.
                top: 64,
                right: 0,
                child: IconButton(
                  icon: const Icon(Icons.settings_outlined, size: 16),
                  tooltip: l10n.settings,
                  onPressed: onOpenSettings,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 24,
                    height: 24,
                  ),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
        // 32 + 6 + 44 + 6 + 32 = 120 of the 124dp available. The SizedBox
        // wrappers are load-bearing: M3 button styles keep a minimum touch
        // target, and without pinning the box the row would measure ~152dp and
        // overflow.
        SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton.filledTonal(
                  tooltip: l10n.reset,
                  icon: const Icon(Icons.replay, size: 18),
                  onPressed: () => resetTimerWithConfirm(context),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: timer.running ? l10n.pause : l10n.start,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 44),
                      shape: const CircleBorder(),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => _handleStartPressed(context),
                    child: Icon(
                      timer.running ? Icons.pause : Icons.play_arrow,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 32,
                height: 32,
                child: IconButton.filledTonal(
                  tooltip: l10n.skip,
                  icon: const Icon(Icons.skip_next, size: 18),
                  onPressed: timer.skip,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints.tightFor(
                    width: 32,
                    height: 32,
                  ),
                  style: IconButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(32, 32),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCentered(
    BuildContext context,
    PomodoroTimer timer,
    String? linkedTitle, {
    required bool medium,
    required bool hasPendingTodos,
  }) {
    final pad = medium ? 24.0 : 16.0;
    return LayoutBuilder(
      builder: (context, box) {
        // Centre the hero in the height that is actually left. The previous
        // version was a `Center` inside a single-child scroll view, which
        // shrink-wraps to the column, so the content hugged the top and left the
        // bottom half of a desktop window empty.
        final minHeight = (box.maxHeight - 16 - 24).clamp(0.0, double.infinity);
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(pad, 16, pad, 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: TimerHero(
                  timer: timer,
                  linkedTitle: linkedTitle,
                  hasPendingTodos: hasPendingTodos,
                  // Sized from the box, not a constant: on a short desktop
                  // window a fixed 260–300dp ring pushed the buttons below the
                  // fold, which is where the primary action must never be.
                  ringSize: TimerHero.ringSizeFor(
                    box.maxHeight - 40,
                    box.maxWidth - pad * 2,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWide(
    BuildContext context,
    PomodoroTimer timer,
    String? linkedTitle, {
    required bool hasPendingTodos,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 3,
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (box.maxHeight - 48).clamp(0.0, double.infinity),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: TimerHero(
                      timer: timer,
                      linkedTitle: linkedTitle,
                      hasPendingTodos: hasPendingTodos,
                      ringSize: TimerHero.ringSizeFor(
                        box.maxHeight - 48,
                        520 - 48,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          // The todo list is a scrollable list of text rows; it needs the extra
          // width far more than the ring does.
          flex: 2,
          child: const TimerTodoSidebar(),
        ),
      ],
    );
  }
}
