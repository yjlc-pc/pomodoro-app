import 'package:flutter/material.dart';

import '../../../core/widgets/animated_check.dart';
import '../domain/todo_item.dart';
import 'start_focus_button.dart';
import 'todo_tile_shared.dart';

/// Wide grid card variant of a todo.
class TodoCardTile extends StatefulWidget {
  const TodoCardTile({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onExpandedChanged,
    required this.onOpenDetail,
    this.onStartFocus,
    this.focusing = false,
    this.focusingPaused = false,
  });

  final TodoItem item;
  final VoidCallback onToggle;
  final VoidCallback onExpandedChanged;
  final VoidCallback onOpenDetail;
  final VoidCallback? onStartFocus;
  final bool focusing;
  final bool focusingPaused;

  @override
  State<TodoCardTile> createState() => _TodoCardTileState();
}

class _TodoCardTileState extends State<TodoCardTile> {
  /// Hovered anywhere on the card, not on the button.
  ///
  /// The start button is invisible until hover, so a MouseRegion around the
  /// button itself could never fire: the pointer always landed on plain card
  /// first. Hover has to be measured on the card and handed down.
  bool _hovered = false;

  /// Keyboard focus, from Tab reaching the card: hover-only affordances are
  /// invisible to keyboard users otherwise.
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final scheme = Theme.of(context).colorScheme;
    final barColor = priorityBarColor(scheme, item);
    final subLine = todoSubLine(
      context,
      item,
      focusing: widget.focusing,
      paused: widget.focusingPaused,
      // Wide cards of finished todos drop the description: it was the main
      // source of height and clutter in the done grid.
      showDescription: !item.done,
    );
    final progress = todoProgress(context, item, widget.onExpandedChanged);
    final reveal = _hovered || _focused;

    return Focus(
      canRequestFocus: false,
      onFocusChange: (hasFocus) {
        if (hasFocus != _focused) setState(() => _focused = hasFocus);
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Opacity(
          // Wide cards of finished todos recede further than narrow rows.
          opacity: item.done ? 0.5 : 1,
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onOpenDetail,
              child: Padding(
                padding: item.done
                    ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
                    : const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (barColor != null)
                      Container(
                        width: 3,
                        height: 24,
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: barColor,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    AnimatedCheck(
                      checked: item.done,
                      onChanged: (_) => widget.onToggle(),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: todoTitleStyle(context, item.done),
                          ),
                          if (subLine != null) ...[
                            const SizedBox(height: 2),
                            subLine,
                          ],
                        ],
                      ),
                    ),
                    ?progress,
                    if (widget.onStartFocus != null) ...[
                      const SizedBox(width: 4),
                      // A grid of 20 cards would otherwise show 20 filled
                      // buttons; on a desktop pointer the card only needs the
                      // one under the cursor. Touch layouts keep it always
                      // visible.
                      StartFocusButton(
                        onPressed: () => widget.onStartFocus!(),
                        focusing: widget.focusing,
                        hoverOnly: true,
                        // A focusing card keeps its badge visible: that is a
                        // state, and states do not disappear when the pointer
                        // leaves.
                        visible: reveal || widget.focusing,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
