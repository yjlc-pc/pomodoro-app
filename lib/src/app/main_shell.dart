import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../core/layout/breakpoints.dart';
import '../features/settings/domain/settings_controller.dart';
import '../core/theme/app_theme.dart';
import '../features/timer/domain/pomodoro_timer.dart';
import '../features/timer/presentation/active_timer_capsule.dart';
import '../features/timer/presentation/timer_actions.dart';
import '../core/widgets/page_backdrop.dart';
import '../features/history/presentation/history_screen.dart';
import '../features/settings/presentation/settings_screen.dart';
import '../features/stats/presentation/stats_screen.dart';
import '../features/timer/presentation/timer_screen.dart';
import '../features/todos/presentation/todo_screen.dart';
import 'phase_announcer.dart';
import 'shell_shortcuts.dart';
import 'shell_navigation.dart';

/// Hosts the three destinations (timer / todo / stats) behind an
/// [IndexedStack] so switching pages never interrupts the running timer.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell>
    with SingleTickerProviderStateMixin {
  int _index = 0;
  late final List<Widget> _screens = [
    TimerScreen(onOpenSettings: _openSettings),
    TodoScreen(onStartFocus: _startFocusOnTodo),
    const StatsScreen(),
    const HistoryScreen(),
  ];

  /// Drives the fade-in of whichever page is on top.
  ///
  /// Only the incoming page animates: the IndexedStack paints a single child at
  /// a time, so fading the stack makes the new page fade in while the previous
  /// one is already gone. An `AnimatedSwitcher` would cross-fade, which means
  /// keeping both pages mounted for the duration — duplicating their State and
  /// resetting scroll positions on every switch.
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 150),
    value: 1,
  );

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    _fade.value = 0;
    _fade.forward();
  }

  /// Starts a session for [todoId] from the todo list and shows it.
  ///
  /// The list is where the intent appears ("this is what I should be doing"), so
  /// acting on it there must not mean a detour through the timer page's sheet.
  void _startFocusOnTodo(String todoId) {
    final timer = context.read<PomodoroTimer>();
    // Tapping the badge of the session already in flight means "show me that
    // session", not "start another one": it used to answer with an error.
    if (isFocusingOn(timer, todoId)) {
      _select(0);
      return;
    }
    if (timer.running) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).alreadyFocusing)),
        );
      _select(0);
      return;
    }
    if (timer.phase != PomodoroPhase.focus) {
      timer.switchTo(PomodoroPhase.focus);
    }
    timer.linkTodo(todoId);
    timer.start();
    _select(0);
  }

  void _openSettings() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
  }

  bool _handleKey(KeyEvent event) => handleShellShortcut(
    event,
    context: context,
    index: _index,
    mounted: mounted,
  );

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Resolved above the Theme below: on the wrist path the Theme is what
    // installs the small type scale, and `Theme.of` here must see the ambient
    // theme we are shrinking, not our own output.
    final baseTheme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // A 160dp face cannot afford the 56dp app bar + 80dp navigation bar, so
        // the shell falls back to a 36dp icon rail. A COMPACT build forces that
        // path at every width; normal builds keep the responsive breakpoints.
        final isWrist = useWristLayout(width);
        final useRail = !isWrist && width >= kExpandedBreakpoint;

        // Wallpaper state is optional at this level: the widget tests build
        // MainShell with only a timer and stores, and a shell that hard-required
        // cosmetic settings would fail those for no reason.
        final settings = context.watch<SettingsController?>();
        final wallpaper = settings?.backgroundImagePath;
        final opacity =
            settings?.backgroundOpacity ??
            SettingsController.defaultBackgroundOpacity;

        final theme = isWrist ? AppTheme.wrist(baseTheme) : baseTheme;
        // The pages hand their own Scaffold/AppBar background to the `surface`
        // role. Making just that role transparent is what lets the wallpaper
        // show through the page bodies while every other container role
        // (surfaceContainer*, primary*, …) keeps the opaque colour it derives
        // from the outer theme.
        final pageTheme = wallpaper == null
            ? theme
            : theme.copyWith(
                colorScheme: theme.colorScheme.copyWith(
                  surface: Colors.transparent,
                ),
                scaffoldBackgroundColor: Colors.transparent,
              );

        return Theme(
          // The four tab pages live inside this Scaffold, so shrinking the type
          // scale here reaches all of them without each screen repeating it.
          data: pageTheme,
          child: PageBackdrop(
            path: wallpaper,
            opacity: opacity,
            // Resolved from the ambient theme, not from pageTheme, whose
            // surface is now fully transparent.
            baseColor: baseTheme.colorScheme.surface,
            child: Scaffold(
              // fit: expand is load-bearing. Once _PhaseAnnouncer below is a
              // non-positioned child, a Stack would otherwise size itself to that
              // child (SizedBox.shrink -> 0x0) instead of the incoming constraints,
              // and every Positioned child would then be laid out inside nothing.
              body: Stack(
                fit: StackFit.expand,
                children: [
                  Positioned.fill(
                    // Fade only the incoming page. Because an IndexedStack paints a
                    // single child at a time, fading it means the new page fades in
                    // while the old one is already gone. The IndexedStack itself
                    // stays a single mounted instance, so no page is duplicated and
                    // no scroll position is lost.
                    child: FadeTransition(
                      opacity: _fade,
                      child: Row(
                        children: [
                          if (useRail) ...[
                            NavigationRail(
                              selectedIndex: _index,
                              onDestinationSelected: _select,
                              labelType: NavigationRailLabelType.all,
                              destinations: navigationRailDestinations(l10n),
                              // Settings used to be reachable only from the
                              // timer toolbar, so changing durations while
                              // looking at 待办 meant a detour through 计时.
                              trailing: Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.only(bottom: 16),
                                    child: IconButton(
                                      tooltip: l10n.settings,
                                      icon: const Icon(Icons.settings_outlined),
                                      onPressed: _openSettings,
                                    ),
                                  ),
                                ),
                              ),
                              // M3's rail defaults to the `surface` role
                              // (NavigationRailDefaults.backgroundColor), unlike
                              // NavigationBar which defaults to
                              // `surfaceContainer`. Since pageTheme makes
                              // `surface` transparent, the rail would otherwise
                              // show the wallpaper. The rail is chrome, not a
                              // page, so it gets the outer opaque surface back.
                              backgroundColor: baseTheme.colorScheme.surface,
                            ),
                            const VerticalDivider(width: 1, thickness: 1),
                          ] else if (isWrist)
                            WristNav(index: _index, onSelect: _select),
                          Expanded(
                            child: IndexedStack(
                              index: _index,
                              children: _screens,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Floating capsule above the navigation while the timer runs and
                  // the user is NOT already on the timer page (it would be redundant
                  // and obscure the ring). Offset it by the NavigationBar height
                  // (~80dp) so it doesn't overlap. There is no room for it on a
                  // watch face, so the wrist layout never shows it.
                  if (!isWrist && (useRail || _index != 0)) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: useRail ? 16 : 96,
                      child: Center(
                        child: ActiveTimerCapsule(onTap: () => _select(0)),
                      ),
                    ),
                  ],
                  // Inside the Scaffold's body, so it can reach the
                  // ScaffoldMessenger this Scaffold installs.
                  const PhaseAnnouncer(),
                ],
              ),
              bottomNavigationBar: useRail || isWrist
                  ? null
                  : NavigationBar(
                      selectedIndex: _index,
                      onDestinationSelected: _select,
                      destinations: navigationDestinations(l10n),
                    ),
            ),
          ),
        );
      },
    );
  }
}
