import 'package:flutter/material.dart';

/// Shown when the todo panel has nothing to list.
class TodoEmptyState extends StatelessWidget {
  const TodoEmptyState({
    super.key,
    required this.dense,
    required this.pendingOnly,
  });

  final bool dense;
  final bool pendingOnly;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 24 : 48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.task_outlined,
              size: dense ? 24 : 48,
              color: scheme.onSurfaceVariant,
            ),
            SizedBox(height: dense ? 8 : 16),
            // The hint is ~16 CJK glyphs wide, so on a wrist it must wrap
            // and centre itself instead of running off the 124dp edge.
            Text(
              pendingOnly
                  ? '没有未完成的待办'
                  : dense
                  ? '还没有待办，点右下角 + 添加吧'
                  : '还没有待办，在上面输入框写点什么',
              style: (dense ? textTheme.bodySmall : textTheme.bodyMedium)
                  ?.copyWith(color: scheme.onSurfaceVariant),
              textAlign: dense ? TextAlign.center : null,
            ),
          ],
        ),
      ),
    );
  }
}
