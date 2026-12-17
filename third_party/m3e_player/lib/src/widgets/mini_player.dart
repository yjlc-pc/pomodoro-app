import 'package:flutter/material.dart';

import '../controller/player_controller.dart';
import '../models/media_item.dart';
import '../theme/m3e_player_theme.dart';
import 'artwork.dart';
import 'seek_bar.dart';
import 'm3e_player_scope.dart';

/// Compact now-playing bar for the bottom of a host app.
///
/// This is the "embed in an existing app" surface: drop it into a `Scaffold`'s
/// `bottomNavigationBar` (or any `Column`/`Stack`) and it inherits the host's
/// [Theme] — no `MaterialApp` wrapper, no required theme extension.
///
/// ```dart
/// Scaffold(
///   body: const MyContent(),
///   bottomNavigationBar: const M3EMiniPlayer(),
/// )
/// ```
///
/// It hides itself automatically when nothing is loaded, so hosts can mount it
/// unconditionally.
class M3EMiniPlayer extends StatelessWidget {
  const M3EMiniPlayer({
    super.key,
    this.controller,
    this.onTap,
    this.showProgress = true,
    this.showSkip = true,
    this.artworkBuilder,
    this.trailing,
    this.margin,
  });

  /// Explicit controller. When null, the ambient [M3EPlayerScope] is used.
  final PlayerController? controller;

  /// Called when the bar is tapped — typically to open [M3EPlayerPage].
  final VoidCallback? onTap;

  /// Whether to draw the thin progress line at the bottom edge.
  final bool showProgress;

  /// Whether to show the next-track button.
  final bool showSkip;

  /// Replaces the default artwork thumbnail.
  final M3EArtworkBuilder? artworkBuilder;

  /// Extra trailing action (e.g. a queue button).
  final Widget? trailing;

  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final player = controller ?? M3EPlayerScope.maybeOf(context);
    if (player == null) return const SizedBox.shrink();
    // Without this, an explicitly passed controller renders once and freezes:
    // no title change on skip, no progress line movement.
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => _M3EMiniPlayerBody(
        controller: player,
        onTap: onTap,
        showProgress: showProgress,
        showSkip: showSkip,
        artworkBuilder: artworkBuilder,
        trailing: trailing,
        margin: margin,
      ),
    );
  }
}

class _M3EMiniPlayerBody extends StatelessWidget {
  const _M3EMiniPlayerBody({
    required this.controller,
    required this.onTap,
    required this.showProgress,
    required this.showSkip,
    required this.artworkBuilder,
    required this.trailing,
    required this.margin,
  });

  final PlayerController controller;
  final VoidCallback? onTap;
  final bool showProgress;
  final bool showSkip;
  final M3EArtworkBuilder? artworkBuilder;
  final Widget? trailing;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final item = controller.current;
    // Collapse cleanly when idle rather than showing an empty chrome bar.
    final visible = item != null;
    final config = M3EPlayerTheme.of(context);
    final scheme = Theme.of(context).colorScheme;

    return AnimatedSize(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.bottomCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: margin ?? EdgeInsets.zero,
              child: Material(
                color: scheme.surfaceContainer,
                clipBehavior: Clip.antiAlias,
                borderRadius: BorderRadius.circular(config.compactRadius),
                child: InkWell(
                  onTap: onTap,
                  child: SizedBox(
                    height: config.miniPlayerHeight,
                    child: Stack(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              SizedBox(
                                width: config.miniPlayerHeight - 26,
                                height: config.miniPlayerHeight - 26,
                                child:
                                    artworkBuilder?.call(context, item) ??
                                    M3EArtwork(
                                      item: item,
                                      radius: BorderRadius.circular(
                                        config.compactRadius * 0.6,
                                      ),
                                    ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _MiniTitle(
                                  controller: controller,
                                  item: item,
                                ),
                              ),
                              if (showSkip)
                                IconButton(
                                  tooltip: '下一首',
                                  onPressed: controller.hasNext
                                      ? controller.next
                                      : null,
                                  icon: const Icon(Icons.skip_next_rounded),
                                  color: scheme.onSurfaceVariant,
                                ),
                              _MiniPlayPause(controller: controller),
                              if (trailing != null) trailing!,
                            ],
                          ),
                        ),
                        if (showProgress)
                          Positioned(
                            // Inset from the rounded corners: a flush bar gets
                            // clipped by the curve and reads as a stray line
                            // hanging below the card.
                            left: config.compactRadius * 0.75,
                            right: config.compactRadius * 0.75,
                            bottom: 4,
                            child: _MiniProgressLine(controller: controller),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }
}

class _MiniTitle extends StatelessWidget {
  const _MiniTitle({required this.controller, required this.item});

  final PlayerController controller;
  final MediaItem item;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    // Buffering and failure both need to show here: the mini bar is often the
    // only surface on screen (e.g. docked above a nav bar), so silently showing
    // the artist would leave a dead track looking merely paused.
    final failed = controller.phase == PlayerPhase.error;
    final subtitle = failed
        ? '播放失败'
        : controller.isBuffering
        ? '正在缓冲…'
        : (item.artist ?? (item.album ?? ''));
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: text.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: scheme.onSurface,
          ),
        ),
        if (subtitle.isNotEmpty)
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall?.copyWith(
              color: failed ? scheme.error : scheme.onSurfaceVariant,
            ),
          ),
      ],
    );
  }
}

class _MiniPlayPause extends StatelessWidget {
  const _MiniPlayPause({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton.filled(
      tooltip: controller.isPlaying ? '暂停' : '播放',
      onPressed: controller.togglePlayPause,
      style: IconButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: const CircleBorder(),
      ),
      icon: controller.isBuffering
          ? M3EBufferingIndicator(size: 18, color: scheme.onPrimary)
          : Icon(
              controller.isPlaying
                  ? Icons.pause_rounded
                  : Icons.play_arrow_rounded,
            ),
    );
  }
}

/// Hairline progress at the bar's bottom edge — no thumb, no labels.
class _MiniProgressLine extends StatelessWidget {
  const _MiniProgressLine({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // With an unknown duration (live streams, before metadata arrives) an
    // indeterminate bar would spin forever and read as "buffering", which is
    // what the buffering subtitle already says. Show nothing instead.
    if (controller.duration.inMilliseconds <= 0) return const SizedBox.shrink();
    return SizedBox(
      height: 2,
      child: LinearProgressIndicator(
        value: controller.progress,
        minHeight: 2,
        backgroundColor: scheme.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation(scheme.primary),
      ),
    );
  }
}
