import 'package:flutter/widgets.dart';

import '../controller/player_controller.dart';
import '../engine/playback_engine.dart';

/// Provides a [PlayerController] to the player widgets below it.
///
/// The scope is the single integration point for hosts: wrap any subtree and
/// every `M3EMiniPlayer` / `M3EPlayerPage` / `M3EPlayerSheet` inside it shares
/// one playback session. Because it is an [InheritedNotifier], descendants
/// rebuild on playback changes without any external state-management package.
///
/// ```dart
/// M3EPlayerScope(
///   controller: controller,
///   child: MaterialApp(
///     home: Scaffold(body: M3EMiniPlayer()),
///   ),
/// )
/// ```
///
/// Put the scope **above** `MaterialApp` when the mini player must survive
/// route changes, and use a `Navigator` observer if you want a persistent bar
/// across pushes.
class M3EPlayerScope extends InheritedNotifier<PlayerController> {
  const M3EPlayerScope({
    super.key,
    required PlayerController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Reads the controller and subscribes the caller to playback changes.
  static PlayerController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<M3EPlayerScope>();
    assert(
      scope != null,
      'M3EPlayerScope.of() was called with a context that does not contain an '
      'M3EPlayerScope.\nWrap your widget tree in M3EPlayerScope(controller: ...) '
      'or pass a controller directly to the player widget.',
    );
    return scope!.notifier!;
  }

  /// Reads the controller **without** subscribing — use inside callbacks.
  static PlayerController read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<M3EPlayerScope>();
    assert(scope != null, 'No M3EPlayerScope above this context.');
    return scope!.notifier!;
  }

  /// Like [of] but returns `null` instead of asserting.
  static PlayerController? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<M3EPlayerScope>()
        ?.notifier;
  }
}

/// Convenience for hosts that own the engine lifecycle.
///
/// ```dart
/// M3EPlayerHost(
///   engine: MediaKitPlaybackEngine(),
///   builder: (controller) => MyApp(),
/// )
/// ```
///
/// The controller (and therefore the engine) is created once, disposed with the
/// widget, and does not leak across hot reloads.
class M3EPlayerHost extends StatefulWidget {
  const M3EPlayerHost({
    super.key,
    required this.engine,
    required this.builder,
    this.autoPlay = true,
  });

  /// Engine factory target; created once on first build.
  final PlaybackEngine engine;
  final Widget Function(PlayerController controller) builder;

  /// Forwarded to [PlayerController.autoPlay].
  final bool autoPlay;

  @override
  State<M3EPlayerHost> createState() => _M3EPlayerHostState();
}

class _M3EPlayerHostState extends State<M3EPlayerHost> {
  late PlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = PlayerController(widget.engine, autoPlay: widget.autoPlay);
    _controller.initialize();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return M3EPlayerScope(
      controller: _controller,
      child: widget.builder(_controller),
    );
  }
}
