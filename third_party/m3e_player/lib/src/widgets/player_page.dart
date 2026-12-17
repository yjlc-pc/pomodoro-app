import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../controller/player_controller.dart';
import '../models/media_item.dart';
import '../theme/m3e_player_theme.dart';
import 'artwork.dart';
import 'controls.dart';
import 'm3e_player_scope.dart';
import 'seek_bar.dart';

/// Width below which the player uses the stacked (portrait) layout.
const double _wideBreakpoint = 720;

/// Maximum edge of the hero artwork, so a tall window does not turn the cover
/// into a wall of pixels.
const double _heroMax = 420;

/// Full player surface: artwork, scrubber, transport, and a queue sheet.
///
/// Design notes (M3 Expressive):
/// * The artwork is the hero — it takes the largest share of the viewport and
///   scales slightly on a spatial spring when playback starts.
/// * Controls sit on a **pill** (`surfaceContainer`) rather than a flat bar, the
///   expressive treatment for grouped actions.
/// * Everything is sized from the host [Theme]. Above [_wideBreakpoint] the hero
///   and the controls sit side by side instead of stacking, because a desktop
///   window stretched into a portrait column reads as a phone screenshot.
class M3EPlayerPage extends StatelessWidget {
  const M3EPlayerPage({
    super.key,
    this.controller,
    this.artworkBuilder,
    this.actions = const [],
    this.onClose,
    this.videoBuilder,
    this.artworkOverlay,
    this.showQueueButton = true,
    this.showVolume = true,
    this.padding = const EdgeInsets.fromLTRB(24, 8, 24, 24),
  });

  /// Explicit controller; falls back to the ambient [M3EPlayerScope].
  final PlayerController? controller;

  /// Replaces the artwork with a caller-supplied view (this app puts lyrics
  /// here). `null` keeps the artwork.
  final Widget? artworkOverlay;

  /// Replaces the default artwork rendering.
  final M3EArtworkBuilder? artworkBuilder;

  /// Extra actions shown in the top bar (e.g. share, favourite).
  final List<Widget> actions;

  /// When provided, a back button appears in the top bar.
  final VoidCallback? onClose;

  /// Renders a video surface instead of artwork when the engine provides one.
  final WidgetBuilder? videoBuilder;

  /// Whether to show the queue button.
  final bool showQueueButton;

  /// Whether to show the volume slider in the wide layout.
  final bool showVolume;

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final player = controller ?? M3EPlayerScope.maybeOf(context);
    if (player == null) return const SizedBox.shrink();
    // An explicitly passed controller has no InheritedNotifier above it, so
    // without this the page renders once and then freezes: the title would not
    // follow a track change and the elapsed time would never advance.
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => _M3EPlayerPageBody(
        controller: player,
        artworkBuilder: artworkBuilder,
        actions: actions,
        onClose: onClose,
        videoBuilder: videoBuilder,
        artworkOverlay: artworkOverlay,
        showQueueButton: showQueueButton,
        showVolume: showVolume,
        padding: padding,
      ),
    );
  }
}

class _M3EPlayerPageBody extends StatelessWidget {
  const _M3EPlayerPageBody({
    required this.controller,
    required this.artworkBuilder,
    required this.actions,
    required this.onClose,
    required this.videoBuilder,
    required this.artworkOverlay,
    required this.showQueueButton,
    required this.showVolume,
    required this.padding,
  });

  final PlayerController controller;
  final M3EArtworkBuilder? artworkBuilder;
  final List<Widget> actions;
  final VoidCallback? onClose;
  final WidgetBuilder? videoBuilder;
  final Widget? artworkOverlay;
  final bool showQueueButton;
  final bool showVolume;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final config = M3EPlayerTheme.of(context);
    final item = controller.current;

    // Video takes over the hero slot when both the engine and the host opt in.
    final engineVideo = controller.capabilities.hasVideo
        ? controller.engine.buildVideoSurface(context)
        : null;
    final video = videoBuilder?.call(context) ?? engineVideo;

    final hero = artworkOverlay ??
        (video != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(config.surfaceRadius),
                child: video,
              )
            : M3ESpringArtwork(
                item: item,
                isPlaying: controller.isPlaying,
                builder: artworkBuilder,
              ));

    return M3EArtworkBackdrop(
      item: item,
      child: CallbackShortcuts(
        // A persistent media surface is used without looking at it, and on
        // desktop there was no way to play/pause or skip without a pointer.
        // Bindings are scoped to the page, so a host that maps space to
        // something else keeps its own handler while this surface is closed.
        bindings: <ShortcutActivator, VoidCallback>{
          const SingleActivator(LogicalKeyboardKey.space):
              controller.togglePlayPause,
          const SingleActivator(LogicalKeyboardKey.mediaPlayPause):
              controller.togglePlayPause,
          const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
              controller.seek(_clampSeek(const Duration(seconds: -10))),
          const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
              controller.seek(_clampSeek(const Duration(seconds: 10))),
          const SingleActivator(LogicalKeyboardKey.mediaTrackPrevious):
              controller.previous,
          const SingleActivator(LogicalKeyboardKey.mediaTrackNext):
              controller.next,
        },
        // Key events bubble from the focused node *up*, and `CallbackShortcuts`
        // hangs its bindings on a node that never takes focus itself. The
        // focusable node therefore has to sit inside it — placed outside,
        // nothing reaches the bindings. Autofocusing here also makes the page
        // the default target of a freshly pushed route, which otherwise has
        // nothing focusable and silently swallows every shortcut.
        child: Focus(
          autofocus: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // The blurred cover is decorative: text underneath it has no
              // guaranteed contrast (measured 3.3:1 for the artist line). A scrim
              // that fades in toward the controls restores it without flattening
              // the whole surface.
              const IgnorePointer(child: _BottomScrim()),
              SafeArea(
                child: Column(
                  children: [
                    _TopBar(
                      controller: controller,
                      onClose: onClose,
                      actions: actions,
                      showQueueButton: showQueueButton,
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= _wideBreakpoint;
                          return Center(
                            child: ConstrainedBox(
                              // Cap the whole block so an ultrawide window does not
                              // spread the controls to the screen edges.
                              constraints: const BoxConstraints(maxWidth: 1080),
                              child: Padding(
                                padding: padding,
                                child: wide
                                    ? _WideLayout(
                                        controller: controller,
                                        item: item,
                                        hero: hero,
                                        showVolume: showVolume,
                                      )
                                    : _NarrowLayout(
                                        controller: controller,
                                        item: item,
                                        hero: hero,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Relative seek clamped to the track, so an arrow key at either end is a
  /// no-op instead of an engine error.
  Duration _clampSeek(Duration delta) {
    final target = controller.position + delta;
    if (target < Duration.zero) return Duration.zero;
    final duration = controller.duration;
    if (duration > Duration.zero && target > duration) return duration;
    return target;
  }
}

/// Portrait / narrow window: hero above the controls.
class _NarrowLayout extends StatelessWidget {
  const _NarrowLayout({
    required this.controller,
    required this.item,
    required this.hero,
  });

  final PlayerController controller;
  final MediaItem? item;
  final Widget hero;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Align(
            // Bias the hero low in its slot but keep a little air underneath.
            // Pure bottom alignment dumps every spare pixel above the cover (a
            // 176pt dead band under the top bar on a 900pt-tall phone); pure
            // centring instead opens a gap between cover and title that reads
            // as a mistake. 0.6 splits the slack roughly 3:1.
            alignment: const Alignment(0, 0.6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _heroMax,
                maxHeight: _heroMax,
              ),
              child: AspectRatio(aspectRatio: 1, child: hero),
            ),
          ),
        ),
        const SizedBox(height: 24),
        _ErrorNotice(controller: controller),
        _TrackInfo(controller: controller, item: item),
        const SizedBox(height: 16),
        M3ESeekBar(controller: controller),
        const SizedBox(height: 8),
        _TransportBar(controller: controller),
      ],
    );
  }
}

/// Wide window: hero on the left, controls as a column on the right.
class _WideLayout extends StatelessWidget {
  const _WideLayout({
    required this.controller,
    required this.item,
    required this.hero,
    required this.showVolume,
  });

  final PlayerController controller;
  final MediaItem? item;
  final Widget hero;
  final bool showVolume;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: _heroMax,
                maxHeight: _heroMax,
              ),
              child: AspectRatio(aspectRatio: 1, child: hero),
            ),
          ),
        ),
        const SizedBox(width: 48),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ErrorNotice(controller: controller),
              _TrackInfo(
                controller: controller,
                item: item,
                align: CrossAxisAlignment.start,
                textAlign: TextAlign.start,
              ),
              const SizedBox(height: 24),
              M3ESeekBar(controller: controller),
              const SizedBox(height: 16),
              _TransportBar(controller: controller),
              if (showVolume) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: M3EVolumeControl(controller: controller),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Surfaces an engine error. Without it a failed track is indistinguishable
/// from a paused one: `phase` flips to [PlayerPhase.error] and every other
/// affordance silently keeps its normal appearance.
class _ErrorNotice extends StatelessWidget {
  const _ErrorNotice({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    if (controller.phase != PlayerPhase.error) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final message = controller.error?.toString().trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(
            M3EPlayerTheme.of(context).compactRadius,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 18,
              color: scheme.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message == null || message.isEmpty ? '播放失败' : '播放失败：$message',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: scheme.onErrorContainer),
              ),
            ),
            const SizedBox(width: 4),
            // Retrying is the only useful action here, and it must be reachable
            // from the surface that reported the failure.
            IconButton(
              tooltip: '重试',
              visualDensity: VisualDensity.compact,
              onPressed: controller.current == null
                  ? null
                  : () => controller.open(controller.current!),
              icon: Icon(
                Icons.refresh_rounded,
                size: 18,
                color: scheme.onErrorContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Vertical scrim that fades the artwork into the surface toward the controls.
class _BottomScrim extends StatelessWidget {
  const _BottomScrim();

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            surface.withValues(alpha: 0),
            surface.withValues(alpha: 0.32),
            surface.withValues(alpha: 0.88),
          ],
          stops: const [0.32, 0.64, 1],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.controller,
    required this.onClose,
    required this.actions,
    required this.showQueueButton,
  });

  final PlayerController controller;
  final VoidCallback? onClose;
  final List<Widget> actions;
  final bool showQueueButton;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Row(
        children: [
          if (onClose != null)
            IconButton(
              tooltip: '收起',
              onPressed: onClose,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
              iconSize: 28,
              color: scheme.onSurface,
            )
          else
            const SizedBox(width: 48),
          const Spacer(),
          ...actions,
          if (showQueueButton)
            Builder(
              builder: (context) => IconButton(
                tooltip: '播放队列',
                onPressed: () => showM3EQueueSheet(context, controller),
                icon: const Icon(Icons.queue_music_rounded),
                color: scheme.onSurface,
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens the queue as a bottom sheet, width-capped so it does not stretch
/// across a desktop window.
Future<void> showM3EQueueSheet(
  BuildContext context,
  PlayerController controller,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    builder: (_) => M3EQueueSheet(controller: controller),
  );
}

class _TrackInfo extends StatelessWidget {
  const _TrackInfo({
    required this.controller,
    required this.item,
    this.align = CrossAxisAlignment.center,
    this.textAlign = TextAlign.center,
  });

  final PlayerController controller;
  final MediaItem? item;
  final CrossAxisAlignment align;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final current = item;
    final type = text.headlineSmall?.copyWith(fontWeight: FontWeight.w700);
    if (current == null) {
      return Text(
        '没有正在播放的内容',
        textAlign: textAlign,
        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      );
    }
    final subtitle = [
      current.artist,
      current.album,
    ].whereType<String>().join(' · ');
    return Column(
      crossAxisAlignment: align,
      children: [
        Text(
          current.displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: type?.copyWith(color: scheme.onSurface),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: textAlign,
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class _TransportBar extends StatelessWidget {
  const _TransportBar({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final config = M3EPlayerTheme.of(context);
    final scheme = Theme.of(context).colorScheme;
    final gap = config.controlsGap;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(config.surfaceRadius),
      ),
      // Even gaps rather than `spaceEvenly`: the 64pt play button is much wider
      // than the 22pt icons, so distributing the leftover space equally leaves
      // visibly different centre-to-centre distances (measured 182 / 240 / 232
      // / 190 px). Pinning the four small buttons to fixed gaps keeps the row
      // optically regular.
      //
      // Below ~340pt the five taps plus their gaps no longer fit (they need
      // 336pt with the outer padding) and the Row overflowed by 64px on a
      // 320pt window. Shrinking the whole cluster proportionally keeps the
      // relative sizes intact instead of dropping a control the user needs.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            M3EShuffleButton(controller: controller),
            SizedBox(width: gap),
            M3ESkipButton(
              onPressed: controller.previous,
              icon: Icons.skip_previous_rounded,
              enabled: controller.hasPrevious,
              tooltip: '上一首',
            ),
            SizedBox(width: gap),
            M3EPlayPauseButton(controller: controller, size: 64),
            SizedBox(width: gap),
            M3ESkipButton(
              onPressed: controller.next,
              icon: Icons.skip_next_rounded,
              enabled:
                  controller.hasNext ||
                  controller.repeatMode != PlayerRepeatMode.off,
              tooltip: '下一首',
            ),
            SizedBox(width: gap),
            M3ERepeatButton(controller: controller),
          ],
        ),
      ),
    );
  }
}

/// Scrollable queue with tap-to-jump and swipe-to-remove.
class M3EQueueSheet extends StatelessWidget {
  const M3EQueueSheet({super.key, required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 640,
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: _QueueList(controller: controller),
          ),
        ),
      ),
    );
  }
}

class _QueueList extends StatelessWidget {
  const _QueueList({required this.controller});

  final PlayerController controller;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final config = M3EPlayerTheme.of(context);
    final queue = controller.queue;
    final currentIndex = controller.index;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
          child: Row(
            children: [
              Text(
                '播放队列',
                style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              Text(
                '${queue.length} 首',
                style: text.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (queue.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Center(
              child: Text(
                '队列为空',
                style: text.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          )
        else
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 16),
              itemCount: queue.length,
              itemBuilder: (context, i) {
                final item = queue[i];
                final active = i == currentIndex;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 2),
                  child: Dismissible(
                    // Keyed by track rather than position so removing one row
                    // does not make the rows below reuse its animation state.
                    key: ValueKey('${item.key}#$i'),
                    direction: DismissDirection.endToStart,
                    background: _DismissBackground(
                      radius: config.compactRadius,
                    ),
                    onDismissed: (_) => controller.removeAt(i),
                    child: Material(
                      color: active
                          ? scheme.secondaryContainer
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(config.compactRadius),
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: SizedBox(
                          width: 40,
                          height: 40,
                          child: M3EArtwork(
                            item: item,
                            radius: BorderRadius.circular(
                              config.compactRadius * 0.5,
                            ),
                          ),
                        ),
                        title: Text(
                          item.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodyLarge?.copyWith(
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: active
                                ? scheme.onSecondaryContainer
                                : scheme.onSurface,
                          ),
                        ),
                        subtitle: item.artist == null
                            ? null
                            : Text(
                                item.artist!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: text.bodySmall?.copyWith(
                                  color: active
                                      ? scheme.onSecondaryContainer.withValues(
                                          alpha: 0.8,
                                        )
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                        trailing: active
                            ? Icon(
                                Icons.graphic_eq_rounded,
                                color: scheme.onSecondaryContainer,
                              )
                            : null,
                        onTap: () {
                          controller.jumpTo(i);
                          Navigator.of(context).maybePop();
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

/// The red panel revealed while swiping a queue row away.
class _DismissBackground extends StatelessWidget {
  const _DismissBackground({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(Icons.delete_outline_rounded, color: scheme.onErrorContainer),
    );
  }
}
