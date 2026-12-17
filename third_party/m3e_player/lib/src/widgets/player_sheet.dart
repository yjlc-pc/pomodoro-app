import 'package:flutter/material.dart';

import '../controller/player_controller.dart';
import '../models/media_item.dart';
import '../theme/m3e_player_theme.dart';
import 'artwork.dart';
import 'controls.dart';
import 'm3e_player_scope.dart';
import 'player_page.dart';
import 'seek_bar.dart';

/// A medium-size bottom sheet player — the "half expanded" surface between the
/// mini bar and the full page.
///
/// Expressive treatment: the sheet's top corners use a large radius while the
/// bottom stays square (a *pinched* shape), and the artwork sits in a squircle
/// that scales on tap.
///
/// Show it with [showM3EPlayerSheet], which wires the drag handle and route.
/// When [onExpand] is supplied the sheet grows its own expand affordance and
/// closes itself before running the callback, so the host can push a full page
/// without leaving a sheet stacked underneath it.
Future<void> showM3EPlayerSheet(
  BuildContext context, {
  PlayerController? controller,
  bool isScrollControlled = true,
  VoidCallback? onExpand,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    builder: (sheetContext) => M3EPlayerSheet(
      controller: controller,
      onExpand: onExpand == null
          ? null
          : () {
              Navigator.of(sheetContext).maybePop();
              onExpand();
            },
    ),
  );
}

/// The sheet content. Usable directly inside a `showModalBottomSheet` builder
/// or as a persistent element of a host layout.
class M3EPlayerSheet extends StatelessWidget {
  const M3EPlayerSheet({
    super.key,
    this.controller,
    this.artworkBuilder,
    this.showQueueAction = true,
    this.onExpand,
    this.footer,
  });

  final PlayerController? controller;
  final M3EArtworkBuilder? artworkBuilder;

  /// Shows a button that opens the queue.
  final bool showQueueAction;

  /// Called when the artwork or the expand affordance is tapped — typically to
  /// push [M3EPlayerPage]. Without it there is no way up from the sheet to the
  /// full surface, which strands the user on the half-expanded state.
  final VoidCallback? onExpand;

  /// Extra content pinned below the transport row.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final player = controller ?? M3EPlayerScope.maybeOf(context);
    if (player == null) return const SizedBox.shrink();
    // Same reason as the page: an explicit controller has no InheritedNotifier
    // above the sheet, so it would otherwise render once and freeze.
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => _M3EPlayerSheetBody(
        controller: player,
        artworkBuilder: artworkBuilder,
        showQueueAction: showQueueAction,
        onExpand: onExpand,
        footer: footer,
      ),
    );
  }
}

class _M3EPlayerSheetBody extends StatelessWidget {
  const _M3EPlayerSheetBody({
    required this.controller,
    required this.artworkBuilder,
    required this.showQueueAction,
    required this.onExpand,
    required this.footer,
  });

  final PlayerController controller;
  final M3EArtworkBuilder? artworkBuilder;
  final bool showQueueAction;
  final VoidCallback? onExpand;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final config = M3EPlayerTheme.of(context);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final item = controller.current;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: onExpand,
                  child: SizedBox(
                    width: 96,
                    height: 96,
                    child: M3ESpringArtwork(
                      item: item,
                      isPlaying: controller.isPlaying,
                      builder: artworkBuilder,
                      radius: BorderRadius.circular(config.surfaceRadius * 0.6),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item?.displayTitle ?? '没有正在播放的内容',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (item?.artist != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          item!.artist!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (onExpand != null)
                  IconButton(
                    tooltip: '展开',
                    onPressed: onExpand,
                    icon: const Icon(Icons.keyboard_arrow_up_rounded),
                    color: scheme.onSurfaceVariant,
                  ),
                if (showQueueAction)
                  IconButton(
                    tooltip: '播放队列',
                    onPressed: () => showM3EQueueSheet(context, controller),
                    icon: const Icon(Icons.queue_music_rounded),
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            if (controller.phase == PlayerPhase.error)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 16,
                      color: scheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '播放失败',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: scheme.error),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            M3ESeekBar(controller: controller, showLabels: true),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                M3EShuffleButton(controller: controller),
                M3ESkipButton(
                  onPressed: controller.previous,
                  icon: Icons.skip_previous_rounded,
                  enabled: controller.hasPrevious,
                  tooltip: '上一首',
                ),
                M3EPlayPauseButton(controller: controller, size: 56),
                M3ESkipButton(
                  onPressed: controller.next,
                  icon: Icons.skip_next_rounded,
                  enabled:
                      controller.hasNext ||
                      controller.repeatMode != PlayerRepeatMode.off,
                  tooltip: '下一首',
                ),
                M3ERepeatButton(controller: controller),
              ],
            ),
            if (footer != null) ...[const SizedBox(height: 8), footer!],
          ],
        ),
      ),
    );
  }
}

// Re-exported so hosts can build their own entry point without importing deep
// paths.
typedef M3EPlayerQueueSheet = M3EQueueSheet;

/// A convenience helper for apps that prefer a plain `MediaItem` list.
extension M3EPlayerSheetHint on PlayerController {
  /// The queue as plain playable references, handy for serialization.
  List<String> get queueUris =>
      queue.map((MediaItem i) => i.uri).toList(growable: false);
}
