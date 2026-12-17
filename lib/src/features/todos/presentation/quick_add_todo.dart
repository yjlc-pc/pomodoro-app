import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/todo_store.dart';

/// Always-visible input row that appends a todo.
///
/// Replaces the dialog behind a floating "+": adding three things in a row is
/// three lines of text instead of three modals, and the input sits at the top of
/// the list where the new item appears rather than in a corner.
class QuickAddTodo extends StatefulWidget {
  const QuickAddTodo({super.key, this.autofocus = false, this.radius = 12});

  final bool autofocus;
  final double radius;

  @override
  State<QuickAddTodo> createState() => _QuickAddTodoState();
}

class _QuickAddTodoState extends State<QuickAddTodo> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _controller.text.trim();
    if (title.isEmpty) return;
    context.read<TodoStore>().add(title);
    _controller.clear();
    // Keep the caret in the field: the next thing to do is usually the next
    // line, not the list.
    _focus.requestFocus();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final canAdd = _controller.text.trim().isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            autofocus: widget.autofocus,
            textInputAction: TextInputAction.done,
            maxLength: 200,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              hintText: '添加待办，回车确认',
              prefixIcon: const Icon(Icons.add_task, size: 20),
              isDense: true,
              counterText: '',
              filled: true,
              fillColor: scheme.surfaceContainerLow,
              contentPadding: const EdgeInsets.symmetric(vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.radius),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filled(
          tooltip: '添加',
          onPressed: canAdd ? _submit : null,
          icon: const Icon(Icons.arrow_upward),
        ),
      ],
    );
  }
}
