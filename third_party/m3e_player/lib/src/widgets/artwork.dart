import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../foundation/m3e_springs.dart';
import '../models/media_item.dart';
import '../theme/m3e_player_theme.dart';
import 'artwork_file.dart';

/// Builds the artwork for [item].
///
/// Images are resolved from [MediaItem.artUri]: `http(s)` URLs load over the
/// network, anything else is treated as a local file path. When the item has no
/// artwork — or loading fails — a procedurally generated tile is shown instead,
/// derived from the item key so a given track always gets the same tile.
typedef M3EArtworkBuilder =
    Widget Function(BuildContext context, MediaItem item);

/// Physical pixel width to decode artwork at, or `null` when the layout width
/// is unknown (an unbounded parent) and full resolution is the only option.
///
/// Embedded covers are routinely 3000x3000. Decoding one at full size costs
/// tens of megabytes of pixels for an image that is drawn into a few hundred —
/// with a queue of such covers that is enough to exhaust the heap, and the
/// byte-size cap on extraction does not help because a 3000x3000 JPEG can be
/// 200 KB.
int? _decodeWidth(BuildContext context, double layoutWidth) {
  if (!layoutWidth.isFinite || layoutWidth <= 0) return null;
  final ratio = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
  final physical = (layoutWidth * ratio).ceil();
  // Never upsample: asking for more than the source only costs memory.
  return physical.clamp(1, 4096);
}

/// Default artwork: remote image, local file, or a deterministic generated tile.
class M3EArtwork extends StatelessWidget {
  const M3EArtwork({
    super.key,
    required this.item,
    this.radius,
    this.fit = BoxFit.cover,
  });

  final MediaItem item;
  final BorderRadius? radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Decoding at layout size keeps a queue of 3000x3000 covers from
        // holding tens of megabytes each.
        final decodeWidth = _decodeWidth(context, constraints.maxWidth);
        return ClipRRect(
          borderRadius:
              radius ??
              BorderRadius.circular(M3EPlayerTheme.of(context).surfaceRadius),
          child: _content(context, decodeWidth),
        );
      },
    );
  }

  Widget _content(BuildContext context, int? decodeWidth) {
    final art = item.artUri;
    final bytes = item.artBytes;
    if (bytes != null && bytes.isNotEmpty) {
      // In-memory covers (embedded ID3/FLAC art) — no location to resolve.
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        cacheWidth: decodeWidth,
        errorBuilder: (_, __, ___) => _GeneratedArtwork(item: item),
      );
    }
    if (art == null || art.isEmpty) {
      return _GeneratedArtwork(item: item);
    }
    if (art.startsWith('http://') || art.startsWith('https://')) {
      return Image.network(
        art,
        fit: fit,
        cacheWidth: decodeWidth,
        errorBuilder: (_, __, ___) => _GeneratedArtwork(item: item),
        loadingBuilder: (context, child, progress) => progress == null
            ? child
            : _GeneratedArtwork(item: item, shimmer: true),
      );
    }
    // Null on platforms without a filesystem (the web).
    return buildLocalImage(
          pathOrUri: art,
          fit: fit,
          cacheWidth: decodeWidth,
          onError: () => _GeneratedArtwork(item: item),
        ) ??
        _GeneratedArtwork(item: item);
  }
}

/// Deterministic gradient tile used when no artwork exists.
class _GeneratedArtwork extends StatelessWidget {
  const _GeneratedArtwork({required this.item, this.shimmer = false});

  final MediaItem item;
  final bool shimmer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Hash the key into a hue offset so each track is stable but distinct.
    final seed = item.key.hashCode.abs();
    final a = scheme.primaryContainer;
    final b = scheme.tertiaryContainer;
    final rotation = seed % 4;
    final gradient = switch (rotation) {
      0 => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [a, b],
      ),
      1 => LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [a, b],
      ),
      2 => LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [b, a],
      ),
      _ => LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [b, a],
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(gradient: gradient),
      child: Center(
        child: Icon(
          Icons.music_note_rounded,
          size: 40,
          color: scheme.onPrimaryContainer.withValues(
            alpha: shimmer ? 0.25 : 0.55,
          ),
        ),
      ),
    );
  }
}

/// Blurred, dimmed artwork used as the backdrop of large player surfaces.
///
/// This is the expressive signature: the artwork bleeds behind the controls so
/// the surface picks up the cover's colour instead of a flat container tint.
class M3EArtworkBackdrop extends StatelessWidget {
  const M3EArtworkBackdrop({
    super.key,
    required this.item,
    required this.child,
  });

  final MediaItem? item;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final config = M3EPlayerTheme.of(context);
    final current = item;
    final art = current?.artUri;
    final bytes = current?.artBytes;
    final hasBytes = bytes != null && bytes.isNotEmpty;
    final hasLocation = art != null && art.isNotEmpty;

    if (!config.showArtworkBlur || (!hasBytes && !hasLocation)) {
      return ColoredBox(color: scheme.surface, child: child);
    }

    final Widget image;
    if (hasBytes) {
      image = Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } else if (art != null && art.startsWith('http')) {
      image = Image.network(
        art,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
      );
    } else {
      image =
          buildLocalImage(
            pathOrUri: art!,
            fit: BoxFit.cover,
            onError: () => const SizedBox.shrink(),
          ) ??
          const SizedBox.shrink();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(
            sigmaX: config.artworkBlurSigma,
            sigmaY: config.artworkBlurSigma,
          ),
          child: image,
        ),
        // Scrim keeps on-colour text legible over arbitrary artwork.
        ColoredBox(color: scheme.surface.withValues(alpha: config.artworkDim)),
        child,
      ],
    );
  }
}

/// Artwork that scales with playback — larger when playing, smaller when
/// paused. This is the expressive "hero moment" cue, animated on a spatial
/// spring so it settles with a slight overshoot.
class M3ESpringArtwork extends StatefulWidget {
  const M3ESpringArtwork({
    super.key,
    required this.item,
    required this.isPlaying,
    this.size = 1.0,
    this.builder,
    this.radius,
  });

  final MediaItem? item;

  /// Drives the scale target.
  final bool isPlaying;

  /// Edge length factor relative to the available square.
  final double size;

  /// Overrides the default [M3EArtwork].
  final M3EArtworkBuilder? builder;

  /// Corner radius of the artwork squircle.
  final BorderRadius? radius;

  @override
  State<M3ESpringArtwork> createState() => _M3ESpringArtworkState();
}

class _M3ESpringArtworkState extends State<M3ESpringArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    value: widget.isPlaying ? 1.0 : 0.0,
  );

  @override
  void didUpdateWidget(M3ESpringArtwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isPlaying != widget.isPlaying) {
      final theme = M3EPlayerTheme.of(context);
      if (theme.motionStyle == M3EMotionStyle.standard) {
        _controller.animateTo(
          widget.isPlaying ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      } else {
        _controller.animateWithSpring(
          theme.spatialSpring,
          target: widget.isPlaying ? 1.0 : 0.0,
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        // Playing: 1.00 → paused: 0.94 gives a calm, breathing feel.
        final scale = 0.94 + 0.06 * _controller.value;
        return Transform.scale(scale: scale, child: child);
      },
      child: item == null
          ? const SizedBox.shrink()
          : (widget.builder?.call(context, item) ??
                M3EArtwork(item: item, radius: widget.radius)),
    );
  }
}

/// Artwork that cross-fades when the track changes, so skipping tracks does not
/// flash the placeholder.
class M3ECrossFadeArtwork extends StatelessWidget {
  const M3ECrossFadeArtwork({super.key, required this.item, this.radius});

  final MediaItem? item;
  final BorderRadius? radius;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      child: item == null
          ? const SizedBox.shrink()
          : M3EArtwork(key: ValueKey(item!.key), item: item!, radius: radius),
    );
  }
}
