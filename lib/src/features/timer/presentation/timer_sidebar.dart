import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../core/widgets/animated_check.dart';
import '../../todos/domain/todo_item.dart';
import '../../todos/domain/todo_sections.dart';
import '../../todos/domain/todo_store.dart';
import '../../todos/presentation/quick_add_todo.dart';
import '../../todos/presentation/start_focus_button.dart';
import '../../todos/presentation/todo_detail_sheet.dart';
import '../../todos/presentation/todo_settle_tracker.dart';
import '../../todos/presentation/todo_tile_shared.dart';
import '../domain/pomodoro_timer.dart';
import 'timer_actions.dart';

/// The wide layout's right-hand list: quick-add on top, pending todos as soft
/// rows, and finished entries collected into quiet tags below.
class TimerTodoSidebar extends StatefulWidget {
  const TimerTodoSidebar({super.key});

  @override
  State<TimerTodoSidebar> createState() => _TimerTodoSidebarState();
}

class _TimerTodoSidebarState extends State<TimerTodoSidebar> {
  /// Whether the finished tags are visible. Starts expanded: the tag row is
  /// compact enough to stay out of the way while still showing recent progress.
  bool _showDone = true;

  /// Holds freshly ticked rows in the pending section until their check
  /// animation finishes, so a row does not jump into the tag cloud mid-tick.
  late final TodoSettleTracker _settle = TodoSettleTracker(
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  /// Runs a focus on [todoId] straight from the sidebar.
  ///
  /// There is nowhere to navigate to — the timer is already on screen — so this
  /// only has to make sure the phase is focus and the session carries the link.
  void _startFocus(BuildContext context, String todoId) {
    final timer = context.read<PomodoroTimer>();
    // The mark on the session already in flight is a state, not a second
    // start: on this page a tap on it has nothing to do.
    if (isFocusingOn(timer, todoId)) return;
    if (timer.running) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).alreadyFocusing)),
        );
      return;
    }
    if (timer.phase != PomodoroPhase.focus) {
      timer.switchTo(PomodoroPhase.focus);
    }
    timer.linkTodo(todoId);
    timer.start();
  }

  void _toggleTodo(TodoStore store, TodoItem item) {
    final wasDone = item.done;
    store.toggle(item.id);
    if (wasDone) {
      _settle.clear(item.id);
      setState(() {});
      return;
    }
    _settle.markDone(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context);
    final timer = context.watch<PomodoroTimer>();
    final store = context.watch<TodoStore>();
    final sections = partitionTodoSections(
      store.items,
      settlingIds: _settle.settlingIds,
      // Recent 30 days only, matching the wide done grid; storage is untouched.
      retireDone: true,
    );
    final pending = sections.pending;
    final done = sections.done;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                l10n.todoHeading,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.1,
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '${pending.length} 项待办',
                  style: textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Padding(
            padding: EdgeInsets.only(right: 4),
            child: QuickAddTodo(radius: 16),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 4, bottom: 24, right: 4),
              children: [
                if (pending.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 8, 0, 8),
                    child: Text(
                      '没有未完成的待办',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (final item in pending)
                  Dismissible(
                    key: ValueKey(item.id),
                    direction: DismissDirection.horizontal,
                    background: todoDeleteBackground(
                      context,
                      Alignment.centerLeft,
                    ),
                    secondaryBackground: todoDeleteBackground(
                      context,
                      Alignment.centerRight,
                    ),
                    onDismissed: (_) => store.remove(item.id),
                    child: _PendingTodoCard(
                      item: item,
                      focusing: timer.linkedTodoId == item.id,
                      focusingPaused:
                          !timer.running &&
                          timer.remaining < timer.phaseDuration,
                      onToggle: () => _toggleTodo(store, item),
                      onOpenDetail: () => showTodoDetailSheet(context, item.id),
                      onStartFocus: () => _startFocus(context, item.id),
                    ),
                  ),
                if (done.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 4, 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _showDone = !_showDone),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_rounded,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '已完成 ${done.length}',
                              style: textTheme.labelLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '近 30 天',
                              style: textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            AnimatedRotation(
                              turns: _showDone ? 0.5 : 0,
                              duration: const Duration(milliseconds: 200),
                              child: Icon(
                                Icons.expand_more,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_showDone)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final item in done)
                          _DoneTodoChip(
                            key: ValueKey('done-${item.id}'),
                            item: item,
                            onToggle: () => _toggleTodo(store, item),
                            onOpenDetail: () =>
                                showTodoDetailSheet(context, item.id),
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A pending todo as a soft, full-width card: generous hit area, clear title,
/// and the start action always within reach.
class _PendingTodoCard extends StatelessWidget {
  const _PendingTodoCard({
    required this.item,
    required this.focusing,
    required this.focusingPaused,
    required this.onToggle,
    required this.onOpenDetail,
    required this.onStartFocus,
  });

  final TodoItem item;
  final bool focusing;
  final bool focusingPaused;
  final VoidCallback onToggle;
  final VoidCallback onOpenDetail;
  final VoidCallback onStartFocus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final subLine = todoSubLine(
      context,
      item,
      focusing: focusing,
      paused: focusingPaused,
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerHigh.withValues(alpha: 0.52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.22),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpenDetail,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 9, 8, 9),
            child: Row(
              children: [
                AnimatedCheck(
                  checked: item.done,
                  size: 22,
                  hitSize: 40,
                  onChanged: (_) => onToggle(),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: item.done
                            ? todoTitleStyle(context, true)
                            : textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                      ),
                      if (subLine != null) ...[
                        const SizedBox(height: 2),
                        subLine,
                      ],
                    ],
                  ),
                ),
                if (!item.done) ...[
                  const SizedBox(width: 6),
                  StartFocusButton(onPressed: onStartFocus, focusing: focusing),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A finished todo as a quiet tonal tag. The check restores it to the pending
/// list; the label opens its detail sheet like any other todo row.
class _DoneTodoChip extends StatelessWidget {
  const _DoneTodoChip({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onOpenDetail,
  });

  final TodoItem item;
  final VoidCallback onToggle;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkResponse(
            onTap: onToggle,
            radius: 16,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 2, 6),
              child: Icon(
                Icons.check_rounded,
                size: 14,
                color: scheme.primary.withValues(alpha: 0.85),
              ),
            ),
          ),
          InkWell(
            onTap: onOpenDetail,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 6, 10, 6),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: Text(
                  item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant.withValues(alpha: 0.9),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
