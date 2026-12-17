import 'package:flutter/material.dart';

import '../../../core/widgets/animated_check.dart';
import '../domain/todo_item.dart';
import 'todo_tile_shared.dart';

/// One sub-step: checkbox plus title, swipe to delete.
class SubTaskRow extends StatelessWidget {
  const SubTaskRow({
    super.key,
    required this.subtask,
    required this.onToggle,
    required this.onRemove,
  });

  final SubTask subtask;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      // Indents the steps under their parent so the relationship is visible.
      padding: const EdgeInsets.only(left: 32),
      child: Dismissible(
        key: ValueKey('dismiss-${subtask.id}'),
        direction: DismissDirection.horizontal,
        onDismissed: (_) => onRemove(),
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          color: scheme.errorContainer,
          child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
        ),
        child: Row(
          children: [
            AnimatedCheck(checked: subtask.done, onChanged: (_) => onToggle()),
            Expanded(
              child: Text(
                subtask.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: todoTitleStyle(context, subtask.done),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
