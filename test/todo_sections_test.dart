import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_item.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_retirement.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_sections.dart';

TodoItem _item(
  String id, {
  bool done = false,
  DateTime? createdAt,
  DateTime? completedAt,
}) {
  return TodoItem(
    id: id,
    title: id,
    done: done,
    createdAt: createdAt ?? DateTime(2026, 1, 1),
    completedAt: completedAt,
  );
}

void main() {
  final now = DateTime(2026, 3, 1);

  group('isDoneVisibleInWideLayout', () {
    test('keeps entries completed less than 30 days ago', () {
      final item = _item(
        'recent',
        done: true,
        completedAt: now.subtract(const Duration(days: 29)),
      );
      expect(isDoneVisibleInWideLayout(item, now: now), isTrue);
    });

    test('retires entries completed 30 days ago or more', () {
      final item = _item(
        'old',
        done: true,
        completedAt: now.subtract(const Duration(days: 30)),
      );
      expect(isDoneVisibleInWideLayout(item, now: now), isFalse);
    });

    test('falls back to createdAt when completedAt is missing', () {
      final old = _item(
        'legacy-old',
        done: true,
        createdAt: now.subtract(const Duration(days: 45)),
      );
      final recent = _item(
        'legacy-recent',
        done: true,
        createdAt: now.subtract(const Duration(days: 3)),
      );
      expect(isDoneVisibleInWideLayout(old, now: now), isFalse);
      expect(isDoneVisibleInWideLayout(recent, now: now), isTrue);
    });
  });

  group('partitionTodoSections', () {
    test(
      'keeps settling done items in pending and skips retiring when off',
      () {
        final items = [
          _item('a'),
          _item(
            'b',
            done: true,
            completedAt: now.subtract(const Duration(days: 90)),
          ),
          _item('c', done: true, completedAt: now),
        ];
        final sections = partitionTodoSections(
          items,
          settlingIds: {'c'},
          retireDone: true,
          now: now,
        );
        expect(sections.pending.map((e) => e.id), ['a', 'c']);
        expect(sections.done, isEmpty);
      },
    );

    test('retains old done entries when retireDone is false', () {
      final items = [
        _item(
          'old',
          done: true,
          completedAt: now.subtract(const Duration(days: 90)),
        ),
      ];
      final sections = partitionTodoSections(
        items,
        settlingIds: const {},
        retireDone: false,
        now: now,
      );
      expect(sections.done.map((e) => e.id), ['old']);
    });
  });
}
