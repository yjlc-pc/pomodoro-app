import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/todo_store.dart';
import '../../timer/domain/pomodoro_timer.dart';
import 'quick_add_todo.dart';
import 'todo_panel.dart';
import '../../../core/layout/breakpoints.dart';

class TodoScreen extends StatelessWidget {
  const TodoScreen({super.key, this.onStartFocus});

  /// Starts a focus session linked to the tapped todo. Supplied by the shell,
  /// which owns both the timer and the navigation to the timer page.
  final ValueChanged<String>? onStartFocus;

  @override
  Widget build(BuildContext context) {
    // Measured above the Scaffold: on a wrist the app bar and the regular FAB
    // cannot be laid out at all (124dp is narrower than a 56dp FAB plus its
    // margin), so the decision has to be made before building them rather than
    // inside the body.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isWrist = useWristLayout(width);
        final wide = !isWrist && width >= kCompactBreakpoint;
        // Selected, not watched: the timer notifies every 200ms while it runs,
        // and with an IndexedStack this page stays mounted the whole time, so
        // a plain watch rebuilt the grid five times a second for a string that
        // changes twice a session. Optional because tests build this page with
        // no timer above it.
        final focusingId = context.select<PomodoroTimer?, String?>(
          (t) => t?.linkedTodoId,
        );
        final focusingPaused = context.select<PomodoroTimer?, bool>(
          (t) => t != null && !t.running && t.remaining < t.phaseDuration,
        );

        final Widget list;
        if (isWrist) {
          // No Center/ConstrainedBox: the whole 124dp is the content column,
          // and the dense panel supplies its own 6dp gutters.
          list = const CustomScrollView(
            slivers: [
              TodoPanel(
                wide: false,
                collapseDone: true,
                dense: true,
                bottomInset: 44,
              ),
            ],
          );
        } else if (wide) {
          // The grid and the field above it share one column, so their edges
          // line up; the column is wider than the reading column used by the
          // timer page because two cards have to fit side by side.
          list = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 960),
              child: Column(
                children: [
                  const Padding(
                    padding: EdgeInsets.fromLTRB(24, 8, 24, 8),
                    child: QuickAddTodo(),
                  ),
                  Expanded(
                    child: CustomScrollView(
                      slivers: [
                        TodoPanel(
                          wide: true,
                          collapseDone: true,
                          onStartFocus: onStartFocus,
                          focusingId: focusingId,
                          focusingPaused: focusingPaused,
                          bottomInset: 24,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          list = Column(
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: QuickAddTodo(),
              ),
              Expanded(
                child: CustomScrollView(
                  slivers: [
                    TodoPanel(
                      wide: false,
                      collapseDone: true,
                      onStartFocus: onStartFocus,
                      focusingId: focusingId,
                      focusingPaused: focusingPaused,
                      bottomInset: 16,
                    ),
                  ],
                ),
              ),
            ],
          );
        }

        return Scaffold(
          appBar: isWrist
              ? null
              : AppBar(
                  title: const Text('待办'),
                  actions: [
                    Consumer<TodoStore>(
                      builder: (context, store, _) => Padding(
                        padding: const EdgeInsets.only(right: 16),
                        child: Center(
                          child: Text(
                            '${store.pendingCount} 项未完成',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: Theme.of(
                                    context,
                                  ).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
          // The add affordance is a permanent field at the top of the list, not
          // a FAB in the far corner that opened a dialog: one less modal, and
          // the input sits where the new item will appear. A watch face has no
          // room for a field, so it keeps the compact FAB and the dialog.
          floatingActionButton: isWrist
              ? FloatingActionButton.small(
                  tooltip: '新增待办',
                  elevation: 2,
                  onPressed: () => _promptAddTodo(context, compact: true),
                  child: const Icon(Icons.add, size: 18),
                )
              : null,
          body: SafeArea(child: list),
        );
      },
    );
  }

  Future<void> _promptAddTodo(
    BuildContext context, {
    bool compact = false,
  }) async {
    final store = context.read<TodoStore>();
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        // The default 40dp horizontal inset leaves 44dp of dialog on a 124dp
        // wrist screen. 4dp still reads as a dialog without clipping the field.
        insetPadding: compact ? const EdgeInsets.all(4) : null,
        title: const Text('新增待办'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 200,
          decoration: const InputDecoration(hintText: '要做点什么？'),
          onSubmitted: (value) {
            if (value.trim().isEmpty) return;
            Navigator.of(dialogContext).pop(value);
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isEmpty) return;
              Navigator.of(dialogContext).pop(controller.text);
            },
            child: const Text('添加'),
          ),
        ],
      ),
    );
    if (title != null && title.trim().isNotEmpty) store.add(title);
  }
}
