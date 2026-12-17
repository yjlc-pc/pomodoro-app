import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../controller/player_controller.dart';
import '../foundation/m3e_springs.dart';
import '../theme/m3e_player_theme.dart';
import 'seek_bar.dart';

/// The signature M3E play/pause control.
///
/// Rather than swapping two icons, the triangle *morphs* into two bars by
/// animating a custom path on a fast spatial spring. This is the expressive
/// "state change as motion" treatment: the glyph itself is the transition.
class M3EPlayPauseButton extends StatefulWidget {
  const M3EPlayPauseButton({
    super.key,
    required this.controller,
    this.size = 64,
    this.showLoading = true,
  });

  final PlayerController controller;

  /// Diameter of the filled circle.
  final double size;

  /// Whether to swap the glyph for a spinner while buffering.
  final bool showLoading;

  @override
  State<M3EPlayPauseButton> createState() => _M3EPlayPauseButtonState();
}

class _M3EPlayPauseButtonState extends State<M3EPlayPauseButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morph = AnimationController(
    vsync: this,
    value: widget.controller.isPlaying ? 1.0 : 0.0,
  );

  PlayerController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sync);
  }

  @override
  void didUpdateWidget(M3EPlayPauseButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_sync);
      widget.controller.addListener(_sync);
      _sync();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_sync);
    _morph.dispose();
    super.dispose();
  }

  void _sync() {
    final target = _controller.isPlaying ? 1.0 : 0.0;
    if ((_morph.value - target).abs() < 0.001) return;
    final theme = M3EPlayerTheme.of(context);
    if (theme.motionStyle == M3EMotionStyle.standard) {
      _morph.animateTo(
        target,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    } else {
      _morph.animateWithSpring(theme.fastSpatialSpring, target: target);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final busy = widget.showLoading && _controller.isBuffering;

    // The glyph is painted, so it carries no text for assistive tech: label it
    // explicitly or the button announces nothing.
    return Semantics(
      button: true,
      label: _controller.isPlaying ? '暂停' : '播放',
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Material(
          color: scheme.primary,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: _controller.togglePlayPause,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: busy
                    ? M3EBufferingIndicator(
                        key: const ValueKey('busy'),
                        size: widget.size * 0.34,
                        color: scheme.onPrimary,
                      )
                    : AnimatedBuilder(
                        key: const ValueKey('glyph'),
                        animation: _morph,
                        builder: (context, _) => CustomPaint(
                          size: Size.square(widget.size * 0.34),
                          painter: _PlayPausePainter(
                            progress: _morph.value,
                            color: scheme.onPrimary,
                          ),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a triangle that collapses into two bars as [progress] goes 0 → 1.
///
/// The triangle's three vertices are interpolated toward the eight vertices of
/// two rounded bars, which reads as one continuous shape rather than a
/// cross-fade.
class _PlayPausePainter extends CustomPainter {
  _PlayPausePainter({required this.progress, required this.color});

  /// 0 = play triangle, 1 = pause bars.
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final t = progress.clamp(0.0, 1.0);
    final w = size.width;
    final h = size.height;

    // Play triangle vertices (slightly right-shifted for optical centering).
    final playPts = <Offset>[
      Offset(w * 0.12, h * 0.05),
      Offset(w * 0.12, h * 0.95),
      Offset(w * 0.95, h * 0.5),
    ];

    // Pause bars: left bar top, left bar bottom, right bar bottom, right bar top.
    final barW = w * 0.26;
    final gap = w * 0.20;
    final leftX = (w - (barW * 2 + gap)) / 2;
    final rightX = leftX + barW + gap;
    final pausePts = <Offset>[
      Offset(leftX, h * 0.1),
      Offset(leftX, h * 0.9),
      Offset(rightX + barW, h * 0.9),
      Offset(rightX + barW, h * 0.1),
    ];

    if (t < 0.999) {
      // Blend the triangle into a 4-point quad by splitting its long edge.
      final path = Path();
      final a = Offset.lerp(playPts[0], pausePts[0], t)!;
      final b = Offset.lerp(playPts[1], pausePts[1], t)!;
      final c = Offset.lerp(playPts[2], pausePts[2], t)!;
      // The fourth point fans out of the triangle's apex.
      final d = Offset.lerp(playPts[2], pausePts[3], t)!;
      path
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..lineTo(d.dx, d.dy)
        ..close();
      canvas.drawPath(path, paint);
      return;
    }

    // Fully paused: two rounded bars.
    final r = Radius.circular(math.min(barW, h * 0.8) * 0.28);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(leftX, h * 0.1, leftX + barW, h * 0.9),
        r,
      ),
      paint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(rightX, h * 0.1, barW, h * 0.8), r),
      paint,
    );
  }

  @override
  bool shouldRepaint(_PlayPausePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}

/// Skip-previous / skip-next buttons.
class M3ESkipButton extends StatelessWidget {
  const M3ESkipButton({
    super.key,
    required this.onPressed,
    required this.icon,
    this.size = 28,
    this.enabled = true,
    this.tooltip,
  });

  final VoidCallback? onPressed;
  final IconData icon;
  final double size;
  final bool enabled;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final button = IconButton(
      onPressed: enabled ? onPressed : null,
      iconSize: size,
      icon: Icon(icon),
      color: scheme.onSurface,
      disabledColor: scheme.onSurface.withValues(alpha: 0.3),
      style: IconButton.styleFrom(
        shape: const CircleBorder(),
        padding: EdgeInsets.all(size * 0.35),
      ),
    );
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

/// Repeat mode toggle that cycles off → all → one, with a badge for "one".
class M3ERepeatButton extends StatelessWidget {
  const M3ERepeatButton({super.key, required this.controller, this.size = 22});

  final PlayerController controller;
  final double size;

  @override
  Widget build(BuildContext context) {
    // Self-sufficient so the button also works when a host drops it into its own
    // bar; inside the page the parent ListenableBuilder already covers it, and
    // a nested one costs a single extra rebuild.
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mode = controller.repeatMode;
    final active = mode != PlayerRepeatMode.off;
    final icon = mode == PlayerRepeatMode.one
        ? Icons.repeat_one_rounded
        : Icons.repeat_rounded;

    return Tooltip(
      message: switch (mode) {
        PlayerRepeatMode.off => '循环：关闭',
        PlayerRepeatMode.all => '循环：列表',
        PlayerRepeatMode.one => '循环：单曲',
      },
      child: IconButton(
        onPressed: controller.capabilities.canRepeat
            ? controller.cycleRepeatMode
            : null,
        iconSize: size,
        icon: Icon(icon),
        color: active ? scheme.primary : scheme.onSurfaceVariant,
        style: IconButton.styleFrom(shape: const CircleBorder()),
      ),
    );
  }
}

/// Shuffle toggle.
class M3EShuffleButton extends StatelessWidget {
  const M3EShuffleButton({super.key, required this.controller, this.size = 22});

  final PlayerController controller;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = controller.shuffleEnabled;
    return Tooltip(
      message: active ? '随机播放：开' : '随机播放：关',
      child: IconButton(
        onPressed: controller.capabilities.canShuffle
            ? () => controller.setShuffle(!active)
            : null,
        iconSize: size,
        icon: const Icon(Icons.shuffle_rounded),
        color: active ? scheme.primary : scheme.onSurfaceVariant,
        style: IconButton.styleFrom(shape: const CircleBorder()),
      ),
    );
  }
}

/// Volume slider with a mute toggle, spring-sized to match the seek bar.
class M3EVolumeControl extends StatelessWidget {
  const M3EVolumeControl({
    super.key,
    required this.controller,
    this.compact = false,
  });

  final PlayerController controller;

  /// Compact renders the icon only, for the mini player.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    // Same reason as the page widgets: a bare `StatelessWidget` reading the
    // controller only repaints when something above it rebuilds. Without this
    // the mute icon and the slider thumb stay put after `setVolume`.
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final volume = controller.volume;
    final muted = volume <= 0.001;
    final icon = muted
        ? Icons.volume_off_rounded
        : volume < 0.5
        ? Icons.volume_down_rounded
        : Icons.volume_up_rounded;

    // A bare icon with no label is invisible to assistive tech, and on desktop
    // it also has no discoverable meaning without hover text.
    final iconButton = IconButton(
      tooltip: muted ? '取消静音' : '静音',
      onPressed: controller.capabilities.canSetVolume
          ? () => controller.setVolume(muted ? 1.0 : 0.0)
          : null,
      iconSize: 22,
      icon: Icon(icon),
      color: scheme.onSurfaceVariant,
      style: IconButton.styleFrom(shape: const CircleBorder()),
    );

    if (compact) return iconButton;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        iconButton,
        SizedBox(
          width: 96,
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            // Only a label: `Slider` already supplies the slider role, the
            // percentage value and increase/decrease actions, and re-declaring
            // those here trips the "increase needs value and increasedValue"
            // assertion in the semantics binder.
            child: Semantics(
              label: '音量',
              child: Slider(
                value: volume.clamp(0.0, 1.0),
                onChanged: controller.capabilities.canSetVolume
                    ? controller.setVolume
                    : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
