import 'package:flutter/material.dart';

import '../../../core/widgets/animated_check.dart';
import '../domain/todo_item.dart';
import 'start_focus_button.dart';
import 'todo_tile_shared.dart';

/// Compact single-column row variant, used by narrow layouts, the timer
/// sidebar and the wrist list.
class TodoListTile extends StatelessWidget {
  const TodoListTile({
    super.key,
    required this.item,
    required this.dense,
    this.compactDone = false,
    required this.onToggle,
    required this.onExpandedChanged,
    required this.onOpenDetail,
    this.onStartFocus,
    this.focusing = false,
    this.focusingPaused = false,
  });

  final TodoItem item;
  final bool dense;
  final VoidCallback onToggle;
  final VoidCallback onExpandedChanged;
  final VoidCallback onOpenDetail;
  final VoidCallback? onStartFocus;
  final bool focusing;
  final bool compactDone;

  /// The session is linked to this todo but currently paused: the state is
  /// still there and has to stay visible, just quieter.
  final bool focusingPaused;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = item.done && compactDone;
    final barColor = dense ? null : priorityBarColor(scheme, item);
    final subLine = dense
        ? null
        : todoSubLine(
            context,
            item,
            focusing: focusing,
            paused: focusingPaused,
            showDescription: !compact,
          );
    final progress = todoProgress(
      context,
      item,
      onExpandedChanged,
      dense: dense,
    );
    final row = Container(
      // Completed rows tighten up: less vertical padding, and the sub-line and
      // priority bar are gone, so the archived pile stays short.
      padding: dense
          ? const EdgeInsets.only(top: 2, bottom: 2, right: 0)
          : EdgeInsets.only(
              left: barColor == null ? 0 : 12,
              right: 4,
              top: compact ? 0 : (item.done ? 2 : 8),
              bottom: compact ? 0 : (item.done ? 2 : 8),
            ),
      child: Row(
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
            size: dense || compact ? 20 : 24,
            hitSize: dense ? 32 : (compact ? 32 : 48),
            onChanged: (_) => onToggle(),
          ),
          Expanded(
            child: InkWell(
              onTap: onOpenDetail,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: compact ? 2 : 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: todoTitleStyle(context, item.done, dense: dense),
                    ),
                    if (subLine != null) ...[
                      const SizedBox(height: 2),
                      subLine,
                    ],
                  ],
                ),
              ),
            ),
          ),
          ?progress,
          if (onStartFocus != null) ...[
            const SizedBox(width: 4),
            StartFocusButton(onPressed: onStartFocus!, focusing: focusing),
          ],
        ],
      ),
    );
    if (!compact) return row;
    return Opacity(opacity: 0.5, child: row);
  }
}
