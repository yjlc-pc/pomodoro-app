import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/layout/breakpoints.dart';
import '../domain/todo_store.dart';

sealed class StartTodoChoice {
  const StartTodoChoice();
}

class StartWithTodo implements StartTodoChoice {
  const StartWithTodo(this.id);
  final String id;
}

class StartWithoutTodo implements StartTodoChoice {
  const StartWithoutTodo();
}

class StartTodoSheet extends StatelessWidget {
  const StartTodoSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final pending = store.items.where((item) => !item.done).toList();
    // A watch face sheet is at most 160dp tall, so 24dp gutters and 56dp rows
    // have to give way: tighter padding, dense one-line tiles and the small text
    // roles are what keep the skip row on screen.
    final compact = useWristLayout(MediaQuery.sizeOf(context).width);
    final theme = Theme.of(context);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: compact ? 8 : 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: compact
                  ? const EdgeInsets.fromLTRB(12, 4, 12, 6)
                  : const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: Text(
                '关联到哪个待办？',
                // Three wrapped lines would not fit; the prompt is short enough
                // to read in the two lines the narrow face gives it.
                maxLines: compact ? 2 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
                style: compact
                    ? theme.textTheme.titleSmall
                    : theme.textTheme.titleMedium,
              ),
            ),
            if (pending.isEmpty)
              Padding(
                padding: compact
                    ? const EdgeInsets.fromLTRB(12, 0, 12, 4)
                    : const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: Text(
                  '没有未完成的待办，直接开始就好',
                  style: compact
                      ? theme.textTheme.bodySmall
                      : theme.textTheme.bodyMedium,
                ),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: pending.length,
                  itemBuilder: (context, index) {
                    final item = pending[index];
                    return ListTile(
                      dense: compact,
                      visualDensity: compact ? VisualDensity.compact : null,
                      contentPadding: compact
                          ? const EdgeInsets.symmetric(horizontal: 12)
                          : null,
                      leading: Icon(
                        Icons.radio_button_unchecked,
                        size: compact ? 16 : 24,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: compact ? theme.textTheme.bodySmall : null,
                      ),
                      onTap: () =>
                          Navigator.of(context).pop(StartWithTodo(item.id)),
                    );
                  },
                ),
              ),
            const Divider(height: 1),
            ListTile(
              dense: compact,
              visualDensity: compact ? VisualDensity.compact : null,
              contentPadding: compact
                  ? const EdgeInsets.symmetric(horizontal: 12)
                  : null,
              leading: Icon(Icons.link_off, size: compact ? 16 : 24),
              title: Text(
                '不关联待办',
                // Two lines, not one: at 11px the label is wider than the
                // space left of a 40dp leading slot, and truncating the action
                // on the only row that can start the timer would be worse.
                maxLines: compact ? 2 : null,
                overflow: compact ? TextOverflow.ellipsis : null,
                style: compact
                    ? theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.primary,
                      )
                    : theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.primary,
                      ),
              ),
              onTap: () => Navigator.of(context).pop(const StartWithoutTodo()),
            ),
          ],
        ),
      ),
    );
  }
}
