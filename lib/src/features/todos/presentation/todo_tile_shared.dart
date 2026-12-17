import 'package:flutter/material.dart';

import '../domain/todo_item.dart';

/// Colour of the priority bar. `normal` deliberately gets no bar at all: it is
/// the default, so absence is the signal and an unremarkable todo stays quiet.
/// A red bar on every row made priority unreadable and turned the list into a
/// picket fence.
///
/// A completed todo keeps its bar, just faded back. Dropping it entirely made
/// a finished row lose *all* of its metadata at once — the bar and the label
/// below the title both vanished, so ticking a todo turned it into a bare
/// title and read like a rendering failure rather than like a finished one.
Color? priorityBarColor(ColorScheme scheme, TodoItem item) {
  final base = switch (item.priority) {
    TodoPriority.high => scheme.error,
    TodoPriority.normal => null,
    TodoPriority.low => scheme.outline,
  };
  if (base == null) return null;
  return item.done ? base.withValues(alpha: 0.32) : base;
}

/// Completed items drop to reduced emphasis: struck-through text on
/// onSurfaceVariant, per the M3 emphasis hierarchy.
TextStyle todoTitleStyle(
  BuildContext context,
  bool done, {
  bool dense = false,
}) {
  final textTheme = Theme.of(context).textTheme;
  final base =
      (dense ? textTheme.bodySmall : textTheme.bodyLarge) ?? const TextStyle();
  if (!done) return base;
  return base.copyWith(
    decoration: TextDecoration.lineThrough,
    color: Theme.of(context).colorScheme.onSurfaceVariant,
  );
}

/// The secondary line under the title: the priority label, then the
/// description. Returns null when there is nothing worth saying, so quiet
/// todos stay a single line tall.
///
/// Completed todos keep it — see [priorityBarColor] for why removing all of a
/// finished row's metadata at once is a worse signal than dimming it.
Widget? todoSubLine(
  BuildContext context,
  TodoItem item, {
  bool focusing = false,
  bool paused = false,
  bool showDescription = true,
}) {
  final scheme = Theme.of(context).colorScheme;
  final style = Theme.of(context).textTheme.bodySmall?.copyWith(
    color: item.done
        ? scheme.onSurfaceVariant.withValues(alpha: 0.6)
        : scheme.onSurfaceVariant,
  );

  // `普通` is the default and printed on almost every row, which made it pure
  // noise; only a deliberate 高/低 is worth a line.
  final detail = <String>[
    if (item.priority != TodoPriority.normal) item.priority.label,
    if (showDescription && item.description.isNotEmpty) item.description,
  ];
  final detailText = detail.isEmpty
      ? null
      : Text(
          detail.join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
  if (!focusing) return detailText;

  // The badge carries the state on its own: colouring the whole subtitle said
  // "专注中 · 高" in one primary bold line, which hid the priority instead of
  // adding to it.
  final badge = Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(
      color: paused ? scheme.surfaceContainerHighest : scheme.primaryContainer,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      paused ? '已暂停' : '专注中',
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        height: 1.3,
        fontWeight: FontWeight.w600,
        color: paused ? scheme.onSurfaceVariant : scheme.onPrimaryContainer,
      ),
    ),
  );
  if (detailText == null) return badge;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      badge,
      const SizedBox(width: 6),
      Flexible(child: detailText),
    ],
  );
}

/// Trailing sub-step progress: a count plus a thin bar. Also the expand
/// affordance — the whole group is tappable.
///
/// [dense] drops the bar and keeps only the count: a 40dp bar plus its padding
/// does not fit next to a title in a 112dp content column.
Widget? todoProgress(
  BuildContext context,
  TodoItem item,
  VoidCallback onTap, {
  bool dense = false,
}) {
  if (!item.hasSubtasks) return null;
  final scheme = Theme.of(context).colorScheme;
  final done = item.doneSubtaskCount;
  final total = item.subtasks.length;
  if (dense) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Text(
          '$done/$total',
          style: Theme.of(
            context,
          ).textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ),
    );
  }
  return InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '$done/$total',
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: 40,
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 4,
              backgroundColor: scheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation(
                item.subtasksComplete ? scheme.primary : scheme.tertiary,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Swipe-to-delete background for a todo row.
Widget todoDeleteBackground(BuildContext context, Alignment alignment) {
  final scheme = Theme.of(context).colorScheme;
  return Container(
    alignment: alignment,
    padding: const EdgeInsets.symmetric(horizontal: 24),
    color: scheme.errorContainer,
    child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
  );
}
