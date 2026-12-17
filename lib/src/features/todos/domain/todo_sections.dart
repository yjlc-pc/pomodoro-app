import 'todo_item.dart';
import 'todo_retirement.dart';

/// The two groups a todo panel draws: everything still actionable (including
/// items ticked a moment ago that are waiting for their check animation to
/// settle) and the completed entries that are still visible in this layout.
class TodoSections {
  const TodoSections({required this.pending, required this.done});

  final List<TodoItem> pending;
  final List<TodoItem> done;
}

/// Splits [items] into pending and done sections.
///
/// [settlingIds] are done items that stay in the pending section until their
/// tick animation finishes. When [retireDone] is true, completed entries older
/// than [kDoneRetirementDays] are omitted from the done section.
TodoSections partitionTodoSections(
  List<TodoItem> items, {
  required Set<String> settlingIds,
  required bool retireDone,
  DateTime? now,
}) {
  final pending = <TodoItem>[];
  final done = <TodoItem>[];
  final current = now ?? DateTime.now();
  for (final item in items) {
    if (!item.done || settlingIds.contains(item.id)) {
      pending.add(item);
    } else if (!retireDone || isDoneVisibleInWideLayout(item, now: current)) {
      done.add(item);
    }
  }
  return TodoSections(pending: pending, done: done);
}
