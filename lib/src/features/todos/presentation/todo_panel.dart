import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/todo_item.dart';
import '../domain/todo_sections.dart';
import '../domain/todo_store.dart';
import 'done_header.dart';
import 'todo_empty_state.dart';
import 'todo_detail_sheet.dart';
import 'todo_settle_tracker.dart';
import 'todo_tile.dart';

/// The todo list, as a sliver suited to a [CustomScrollView].
///
/// Renders a [SliverList] of rows or a wrapped grid of cards depending on
/// [wide]. When [collapseDone] is set, completed entries are folded behind an
/// expandable header instead of trailing the list forever — on a narrow phone
/// the finished pile otherwise pushes everything you still have to do below
/// the fold, and it only ever grows.
class TodoPanel extends StatefulWidget {
  const TodoPanel({
    super.key,
    required this.wide,
    this.collapseDone = false,
    this.dense = false,
    this.onStartFocus,
    this.focusingId,
    this.focusingPaused = false,
    this.pendingOnly = false,
    this.compactDone = false,
    this.bottomInset,
  });

  /// Grid of cards when true, single-column rows when false.
  final bool wide;

  /// Tight 124dp wrist layout: smaller paddings, no card chrome, and rows that
  /// trade the subtitle and priority bar for a wider title. Kept as a flag
  /// rather than inferred from width so the caller decides once, from the same
  /// breakpoint that chose the shell chrome.
  final bool dense;

  /// Folds completed entries behind a header. Only meaningful for the row
  /// layout; the grid layout always shows everything, because a card grid has
  /// no natural "below the fold" to hide behind.
  final bool collapseDone;

  /// Starts a focus session on a todo. When null the row offers no start
  /// affordance — used by callers that cannot navigate to the timer page.
  final ValueChanged<String>? onStartFocus;

  /// Id of the todo the running focus session is about, so its row can say
  /// 「专注中」 instead of looking identical to every other pending row.
  final String? focusingId;

  /// That session is paused right now: the row keeps its mark, quieter.
  final bool focusingPaused;

  /// Hides completed entries entirely instead of folding them behind a header.
  /// Used by the timer page's sidebar, which is a "what could I work on next"
  /// list, not a full todo manager.
  final bool pendingOnly;

  /// Wide layouts render the row variant with the same retired treatment as
  /// done cards: tighter rows, no description, half opacity, and nothing older
  /// than 30 days. Narrow lists keep their original comfortable rows.
  final bool compactDone;

  /// Extra bottom padding to clear floating overlays (FAB / nav bar). When
  /// null the caller's scroll container provides its own placement.
  final double? bottomInset;

  @override
  State<TodoPanel> createState() => _TodoPanelState();
}

class _TodoPanelState extends State<TodoPanel> {
  /// Whether the completed entries are visible. Starts folded; the choice is
  /// deliberately not persisted, so the panel is in the same state every launch
  /// and a long-finished list never reappears expanded on its own.
  bool _showDone = false;

  /// Ids of todos whose sub-steps are showing. Keyed by id rather than held as
  /// a bool so that removing a todo cannot leave a stale entry behind, and so
  /// several can be open at once.
  final Set<String> _expanded = <String>{};

  /// Holds freshly ticked rows in the pending section until their check
  /// animation finishes, so the row does not jump away mid-animation.
  late final TodoSettleTracker _settle = TodoSettleTracker(
    onChanged: () {
      if (mounted) setState(() {});
    },
  );

  void _toggleExpanded(String id) {
    setState(() {
      if (!_expanded.remove(id)) _expanded.add(id);
    });
  }

  void _toggleTodo(String id, TodoStore store) {
    final wasDone = store.items
        .where((item) => item.id == id)
        .map((item) => item.done)
        .firstOrNull;
    if (wasDone == null) return;
    store.toggle(id);
    if (wasDone) {
      // Unticking: move back to the pending section right away. The reverse
      // direction has no animation to collide with, so there is nothing worth
      // delaying here.
      _settle.clear(id);
      setState(() {});
      return;
    }
    // Ticking: keep it in the pending section until the tick settles.
    _settle.markDone(id);
  }

  @override
  void dispose() {
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<TodoStore>();
    final items = store.items;

    final pendingItems = items.where((item) => !item.done).toList();
    if (items.isEmpty || (widget.pendingOnly && pendingItems.isEmpty)) {
      return SliverToBoxAdapter(
        child: TodoEmptyState(
          dense: widget.dense,
          pendingOnly: widget.pendingOnly,
        ),
      );
    }

    final sections = partitionTodoSections(
      items,
      settlingIds: _settle.settlingIds,
      // Wide layouts auto-retire finished cards after 30 days: they stay in
      // storage (narrow layout and history are untouched) but drop out of the
      // desktop done grid so it does not grow without bound. The timer
      // sidebar's compact done rows use the same cutoff.
      retireDone: widget.wide || widget.compactDone,
    );

    Widget tileFor(TodoItem item) => TodoTile(
      // Keyed at the outermost level, not just on the inner Dismissible.
      // SliverList matches its children by *index*, so without a key here
      // ticking a todo (which re-sorts the list, done last) recycles each
      // row's State onto a different todo — the checkbox's animation
      // controller then belongs to another item and never plays for the one
      // you actually clicked.
      key: ValueKey(item.id),
      item: item,
      variant: widget.wide ? TodoTileVariant.card : TodoTileVariant.list,
      dense: widget.dense,
      compactDone: widget.compactDone,
      expanded: _expanded.contains(item.id),
      onExpandedChanged: () => _toggleExpanded(item.id),
      onToggle: () => _toggleTodo(item.id, store),
      onRemove: () => store.remove(item.id),
      onOpenDetail: () => showTodoDetailSheet(context, item.id),
      onStartFocus: widget.onStartFocus == null || item.done
          ? null
          : () => widget.onStartFocus!(item.id),
      focusing: widget.focusingId == item.id,
      focusingPaused: widget.focusingPaused,
      onToggleSubtask: (subId) => store.toggleSubtask(item.id, subId),
      onRemoveSubtask: (subId) => store.removeSubtask(item.id, subId),
    );

    if (widget.wide) {
      final pending = sections.pending;
      final done = sections.done;
      final showDoneSection = widget.collapseDone && done.isNotEmpty;
      return SliverPadding(
        padding: EdgeInsets.fromLTRB(24, 8, 24, widget.bottomInset ?? 24),
        sliver: SliverToBoxAdapter(
          // A real grid: a single full-width column of cards made four todos
          // claim a third of a desktop window and read like a stretched list.
          child: LayoutBuilder(
            builder: (context, box) {
              const gap = 16.0;
              const minCard = 300.0;
              final columns = ((box.maxWidth + gap) / (minCard + gap))
                  .floor()
                  .clamp(1, 3);
              final cardWidth = (box.maxWidth - gap * (columns - 1)) / columns;
              Widget grid(List<TodoItem> entries, {double? gridGap}) {
                final spacing = gridGap ?? gap;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: [
                    for (final item in entries)
                      SizedBox(width: cardWidth, child: tileFor(item)),
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  grid(pending),
                  if (showDoneSection) ...[
                    const SizedBox(height: 8),
                    DoneHeader(
                      count: done.length,
                      expanded: _showDone,
                      onToggle: () => setState(() => _showDone = !_showDone),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      alignment: Alignment.topCenter,
                      child: _showDone
                          ? grid(done, gridGap: 8)
                          : const SizedBox(width: double.infinity),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      );
    }

    final pending = sections.pending;
    final done = sections.done;
    final bottom = widget.bottomInset ?? (widget.dense ? 44 : 96);

    return SliverPadding(
      // 6dp gutters on a wrist: the row's own 32dp tap target already keeps
      // the checkbox clear of the bezel, so 16dp would just eat title width.
      padding: widget.dense
          ? EdgeInsets.fromLTRB(6, 0, 6, bottom)
          : EdgeInsets.fromLTRB(16, 0, 16, bottom),
      sliver: SliverList.list(
        children: [
          for (final item in pending) tileFor(item),
          if (widget.collapseDone && done.isNotEmpty) ...[
            DoneHeader(
              count: done.length,
              expanded: _showDone,
              compact: widget.dense,
              onToggle: () => setState(() => _showDone = !_showDone),
            ),
            // Kept in the tree while collapsed so the list keeps a stable
            // scroll extent instead of jumping when the section expands.
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: _showDone
                  ? Column(children: [for (final item in done) tileFor(item)])
                  : const SizedBox(width: double.infinity),
            ),
          ] else
            for (final item in done) tileFor(item),
        ],
      ),
    );
  }
}
