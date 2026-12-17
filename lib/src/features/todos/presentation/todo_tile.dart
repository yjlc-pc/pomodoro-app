import 'package:flutter/material.dart';

import '../domain/todo_item.dart';
import 'subtask_row.dart';
import 'todo_card_tile.dart';
import 'todo_list_tile.dart';
import 'todo_tile_shared.dart';

/// One todo row, plus its sub-steps when expanded.
///
/// Two visual variants: a dense [TodoTileVariant.list] row for narrow layouts
/// and a [TodoTileVariant.card] for wide grids. Both render the same
/// information — priority bar, title, priority/description sub-line, sub-step
/// progress — so a todo looks the same wherever it appears.
class TodoTile extends StatelessWidget {
  const TodoTile({
    super.key,
    required this.item,
    required this.variant,
    required this.expanded,
    required this.onExpandedChanged,
    required this.onToggle,
    required this.onRemove,
    required this.onOpenDetail,
    required this.onToggleSubtask,
    required this.onRemoveSubtask,
    this.onStartFocus,
    this.focusing = false,
    this.focusingPaused = false,
    this.dense = false,
    this.compactDone = false,
  });

  final TodoItem item;
  final TodoTileVariant variant;

  /// Whether the sub-step list is showing.
  final bool expanded;

  final VoidCallback onExpandedChanged;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  /// Opens the full detail sheet. Tapping the row body routes here so the row
  /// is never a dead zone.
  final VoidCallback onOpenDetail;

  final ValueChanged<String> onToggleSubtask;
  final ValueChanged<String> onRemoveSubtask;

  /// Starts a focus session on this todo. Null hides the affordance — completed
  /// rows, and any host that cannot reach the timer.
  final VoidCallback? onStartFocus;

  /// Whether the running session is about this todo. The row then says so, so
  /// "did my ▶ actually take?" is answerable without going back to the timer.
  final bool focusing;

  /// The session is linked to this todo but currently paused: the state is
  /// still there and has to stay visible, just quieter.
  final bool focusingPaused;

  /// One-line-per-todo rendering for wrist layouts: smaller checkbox, no
  /// sub-line/priority bar and a bare sub-step count instead of a bar.
  final bool dense;

  /// Wide-list retired treatment for done rows: compact, no description,
  /// half opacity. See [TodoPanel.compactDone].
  final bool compactDone;

  @override
  Widget build(BuildContext context) {
    final subtasks = Column(
      children: [
        for (final sub in item.subtasks)
          SubTaskRow(
            key: ValueKey('sub-${item.id}-${sub.id}'),
            subtask: sub,
            onToggle: () => onToggleSubtask(sub.id),
            onRemove: () => onRemoveSubtask(sub.id),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Dismissible(
          key: ValueKey(item.id),
          direction: DismissDirection.horizontal,
          // Two nested horizontal dismissables fight over the same drag, so the
          // parent gives up its swipe while its sub-steps are on screen. The
          // delete button stays available in that state.
          dismissThresholds: const {},
          confirmDismiss: (_) async => !expanded,
          background: todoDeleteBackground(context, Alignment.centerLeft),
          secondaryBackground: todoDeleteBackground(
            context,
            Alignment.centerRight,
          ),
          onDismissed: (_) => onRemove(),
          child: switch (variant) {
            TodoTileVariant.list => TodoListTile(
              item: item,
              dense: dense,
              compactDone: compactDone,
              onToggle: onToggle,
              onExpandedChanged: onExpandedChanged,
              onOpenDetail: onOpenDetail,
              onStartFocus: onStartFocus,
              focusing: focusing,
              focusingPaused: focusingPaused,
            ),
            TodoTileVariant.card => TodoCardTile(
              item: item,
              onToggle: onToggle,
              onExpandedChanged: onExpandedChanged,
              onOpenDetail: onOpenDetail,
              onStartFocus: onStartFocus,
              focusing: focusing,
              focusingPaused: focusingPaused,
            ),
          },
        ),
        if (expanded && item.hasSubtasks) subtasks,
      ],
    );
  }
}

enum TodoTileVariant { list, card }
