import 'package:flutter/material.dart';

/// "Start a focus on this one" — the action a todo list exists to feed.
///
/// It used to live only on the timer page, behind a modal that asked which todo
/// to link: the intent starts on the list, so the button belongs on the row.
class StartFocusButton extends StatelessWidget {
  const StartFocusButton({
    super.key,
    required this.onPressed,
    this.focusing = false,
    this.hoverOnly = false,
    this.visible = true,
  });

  final VoidCallback onPressed;

  /// The session is about this todo: the button becomes a state badge.
  final bool focusing;

  /// Reveal on hover instead of always showing it.
  final bool hoverOnly;

  /// Whether a hover-only button is currently revealed. Decided by the card:
  /// a MouseRegion around the hidden button could never fire, because the
  /// pointer reaches the card's surface first.
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final button = focusing
        ? IconButton.filled(
            tooltip: '这条正在专注，点此回到计时页',
            icon: const Icon(Icons.timer, size: 18),
            onPressed: onPressed,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              minimumSize: const Size(36, 36),
              padding: EdgeInsets.zero,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
            ),
          )
        : IconButton.filledTonal(
            tooltip: '专注这条',
            icon: const Icon(Icons.play_arrow, size: 18),
            onPressed: onPressed,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(
              minimumSize: const Size(36, 36),
              padding: EdgeInsets.zero,
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
          );

    if (!hoverOnly) return button;
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 150),
      child: IgnorePointer(ignoring: !visible, child: button),
    );
  }
}
