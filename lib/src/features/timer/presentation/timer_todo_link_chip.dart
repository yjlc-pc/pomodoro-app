import 'package:flutter/material.dart';

/// What this focus session is about, and the way to change it.
///
/// Unlinked it reads "关联待办" and opens the picker; linked it carries the title
/// with a delete affordance that unlinks. Both states live in one place, right
/// above the start button, because "what am I working on" is decided next to
/// "start".
class TimerTodoLinkChip extends StatelessWidget {
  const TimerTodoLinkChip({
    super.key,
    required this.title,
    required this.onTap,
    required this.onClear,
  });

  final String? title;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final linked = title != null;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: linked
          ? InputChip(
              avatar: Icon(Icons.flag, size: 18, color: scheme.primary),
              label: Text(title!, maxLines: 1, overflow: TextOverflow.ellipsis),
              onPressed: onTap,
              onDeleted: onClear,
              deleteIcon: const Icon(Icons.close, size: 18),
              deleteButtonTooltipMessage: '取消关联',
              tooltip: '更换关联的待办',
            )
          : ActionChip(
              avatar: Icon(
                Icons.link,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              label: const Text('关联待办'),
              onPressed: onTap,
              tooltip: '这次专注想推进哪个待办',
            ),
    );
  }
}
