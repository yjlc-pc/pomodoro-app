import 'package:flutter/material.dart';

/// Tappable header that folds the completed entries.
class DoneHeader extends StatelessWidget {
  const DoneHeader({
    super.key,
    required this.count,
    required this.expanded,
    required this.onToggle,
    this.compact = false,
  });

  final int count;
  final bool expanded;
  final VoidCallback onToggle;

  /// Wrist variant. A 56dp [ListTile] would claim a third of the 160dp screen
  /// for a section nobody taps twice a day, so the compact form is a plain
  /// 20dp row that still keeps the full-width tap target.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    if (compact) {
      return InkWell(
        onTap: onToggle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  expanded ? '收起已完成' : '已完成 $count 项',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall,
                ),
              ),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  Icons.expand_more,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return ListTile(
      onTap: onToggle,
      leading: Icon(Icons.check_circle_outline, color: scheme.onSurfaceVariant),
      title: Text(
        expanded ? '收起已完成' : '已完成 $count 项',
        style: textTheme.labelLarge,
      ),
      trailing: AnimatedRotation(
        turns: expanded ? 0.5 : 0,
        duration: const Duration(milliseconds: 200),
        child: Icon(Icons.expand_more, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
