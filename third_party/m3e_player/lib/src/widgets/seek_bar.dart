import 'package:flutter/material.dart';

import '../controller/player_controller.dart';
import '../theme/m3e_player_theme.dart';

/// Formats a duration as `m:ss`, or `h:mm:ss` past an hour.
String formatM3EDuration(Duration d) {
  if (d.isNegative) d = Duration.zero;
  final hours = d.inHours;
  final minutes = d.inMinutes.remainder(60);
  final seconds = d.inSeconds.remainder(60);
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:$ss';
  }
  return '$minutes:$ss';
}

/// A spring-animated seek bar with a growing thumb ("scrub head").
///
/// Unlike [Slider] this keeps a fixed, thin resting track and grows the thumb
/// only while hovered, dragged, or playing — the expressive treatment for
/// continuous controls. Dragging is decoupled from playback: [onChangeStart]
/// pauses seeking updates, so the thumb never fights the engine.
class M3ESeekBar extends StatefulWidget {
  const M3ESeekBar({
    super.key,
    required this.controller,
    this.showLabels = true,
    this.enabled,
  });

  final PlayerController controller;

  /// Whether to render the elapsed / total time row beneath the track.
  final bool showLabels;

  /// Overrides seek availability (defaults to the engine capability).
  final bool? enabled;

  @override
  State<M3ESeekBar> createState() => _M3ESeekBarState();
}

class _M3ESeekBarState extends State<M3ESeekBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _grow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );

  bool _dragging = false;
  double? _dragFraction;

  bool get _enabled => widget.enabled ?? widget.controller.capabilities.canSeek;

  double get _fraction => _dragFraction ?? widget.controller.progress;

  @override
  void dispose() {
    _grow.dispose();
    super.dispose();
  }

  void _setHover(bool value) {
    if (!_enabled) return;
    if (value || _dragging) {
      _grow.forward();
    } else {
      _grow.reverse();
    }
  }

  void _onDragStart(DragStartDetails details) {
    if (!_enabled) return;
    setState(() {
      _dragging = true;
      _dragFraction = _fractionAt(details.localPosition.dx);
    });
    _grow.forward();
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_enabled || !_dragging) return;
    setState(() => _dragFraction = _fractionAt(details.localPosition.dx));
  }

  void _onDragEnd() {
    if (!_enabled || !_dragging) return;
    final target = _dragFraction;
    setState(() {
      _dragging = false;
      _dragFraction = null;
    });
    _grow.reverse();
    if (target != null) widget.controller.seekToFraction(target);
  }

  /// Relative seek used by accessibility actions and keyboard nudges.
  void _nudge(Duration delta) {
    if (!_enabled) return;
    final duration = widget.controller.duration;
    if (duration <= Duration.zero) return;
    final target = widget.controller.position + delta;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > duration ? duration : target);
    widget.controller.seek(clamped);
  }

  double _fractionAt(double dx) {
    final width = context.size?.width ?? 1.0;
    if (width <= 0) return 0;
    return (dx / width).clamp(0.0, 1.0);
  }

  void _onTapUp(TapUpDetails details) {
    if (!_enabled) return;
    widget.controller.seekToFraction(_fractionAt(details.localPosition.dx));
  }

  @override
  Widget build(BuildContext context) {
    // The bar reads `progress` straight off the controller, so it must also
    // subscribe: a host that drops it into its own layout has no rebuilding
    // ancestor, and the fill would stay frozen at whatever it drew first.
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final config = M3EPlayerTheme.of(context);
    final scheme = theme.colorScheme;
    final controller = widget.controller;
    final live = controller.current?.isLive ?? false;

    // The track is a CustomPaint stack with no text, so expose it as a slider
    // with real value plus increment/decrement actions; otherwise assistive
    // tech sees an unlabelled box and keyboard users cannot seek at all.
    final track = Semantics(
      slider: true,
      enabled: _enabled,
      label: '播放进度',
      value: formatM3EDuration(_positionOnDrag(controller)),
      increasedValue: formatM3EDuration(
        _positionOnDrag(controller) + const Duration(seconds: 5),
      ),
      decreasedValue: formatM3EDuration(
        _positionOnDrag(controller) - const Duration(seconds: 5),
      ),
      onIncrease: () => _nudge(const Duration(seconds: 5)),
      onDecrease: () => _nudge(const Duration(seconds: -5)),
      child: MouseRegion(
        cursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => _setHover(true),
        onExit: (_) => _setHover(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _onTapUp,
          onHorizontalDragStart: _onDragStart,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: (_) => _onDragEnd(),
          onHorizontalDragCancel: _onDragEnd,
          child: SizedBox(
            height: 36,
            child: AnimatedBuilder(
              animation: _grow,
              builder: (context, _) {
                final grow = 0.6 + 0.4 * _grow.value;
                final trackHeight = config.progressTrackHeight;
                final thumbRadius = config.progressThumbRadius * grow;
                final fill = _fraction.clamp(0.0, 1.0);
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final width = constraints.maxWidth;
                    final thumbX = (width * fill).clamp(0.0, width);
                    return Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        // Resting track. `surfaceContainerHighest` is close to
                        // the scrim-washed backdrop and measured almost
                        // invisible on the light theme, so the remaining part of
                        // the bar gets a translucent onSurface wash instead —
                        // that tracks both brightnesses.
                        Container(
                          height: trackHeight,
                          decoration: BoxDecoration(
                            color: scheme.onSurface.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(trackHeight),
                          ),
                        ),
                        // Filled portion, animated by spring when not dragging.
                        AnimatedContainer(
                          duration: _dragging
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          height: trackHeight,
                          width: thumbX,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            borderRadius: BorderRadius.circular(trackHeight),
                          ),
                        ),
                        // Scrub head.
                        Positioned(
                          left: (thumbX - thumbRadius).clamp(
                            0.0,
                            width - thumbRadius * 2,
                          ),
                          child: Container(
                            width: thumbRadius * 2,
                            height: thumbRadius * 2,
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );

    if (!widget.showLabels) {
      return live ? const SizedBox.shrink() : track;
    }

    // The labels sit over the blurred cover, where `onSurfaceVariant` measured
    // about 3.3:1 — under the 4.5:1 floor for small text. `onSurface` on the
    // same backdrop clears it.
    final labelStyle = theme.textTheme.labelMedium?.copyWith(
      color: scheme.onSurface.withValues(alpha: 0.78),
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        track,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                live ? 'LIVE' : formatM3EDuration(_positionOnDrag(controller)),
                style: labelStyle,
              ),
              Text(
                live ? '' : formatM3EDuration(controller.duration),
                style: labelStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Duration _positionOnDrag(PlayerController controller) {
    final f = _dragFraction;
    if (f == null || controller.duration.inMilliseconds <= 0) {
      return controller.position;
    }
    return Duration(
      milliseconds: (controller.duration.inMilliseconds * f).round(),
    );
  }
}

/// A compact circular progress indicator used while buffering.
class M3EBufferingIndicator extends StatelessWidget {
  const M3EBufferingIndicator({super.key, this.size = 20, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        strokeWidth: 2.5,
        color: color ?? Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
