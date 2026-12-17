import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_item.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> emptyPrefs() async {
    SharedPreferences.setMockInitialValues({});
    return SharedPreferences.getInstance();
  }

  group('TodoItem', () {
    test(
      'loads a blob written before priority/description/subtasks existed',
      () {
        final legacy = TodoItem.fromJson({
          'id': 'old-1',
          'title': '没有新字段的待办',
          'done': false,
          'createdAt': '2024-01-01T00:00:00.000',
        });

        expect(legacy.title, '没有新字段的待办');
        expect(legacy.priority, TodoPriority.normal);
        expect(legacy.description, isEmpty);
        expect(legacy.subtasks, isEmpty);
      },
    );

    test(
      'unknown priority falls back to normal; copyWith and JSON round-trip',
      () {
        final item = TodoItem.fromJson({
          'id': 'x',
          'title': 't',
          'done': false,
          'priority': 'urgent-ish',
          'createdAt': '2024-01-01T00:00:00.000',
        });
        expect(item.priority, TodoPriority.normal);

        final source = TodoItem(
          id: 'a1',
          title: '专注 25 分钟',
          done: true,
          createdAt: DateTime(2024, 6, 15, 10, 30),
        );
        final restored = TodoItem.fromJson(source.toJson());
        expect(restored.id, source.id);
        expect(restored.title, source.title);
        expect(restored.done, source.done);
        expect(restored.createdAt, source.createdAt);

        final toggled = source.copyWith(done: false);
        expect(toggled.done, isFalse);
        expect(toggled.id, source.id);
        expect(toggled.title, source.title);
      },
    );
  });

  group('TodoStore', () {
    late TodoStore store;

    setUp(() {
      store = TodoStore();
    });

    test('add appends a pending item and ignores blank titles', () {
      store.add('任务一');
      store.add('');
      store.add('   ');

      expect(store.items, hasLength(1));
      expect(store.items.first.title, '任务一');
      expect(store.items.first.done, isFalse);
      expect(store.pendingCount, 1);
      expect(store.doneCount, 0);
    });

    test('toggle flips done; remove deletes', () {
      store.add('任务一');
      store.add('任务二');
      final id = store.items.first.id;

      TodoItem byId(String id) => store.items.singleWhere((e) => e.id == id);

      store.toggle(id);
      expect(byId(id).done, isTrue);
      store.toggle(id);
      expect(byId(id).done, isFalse);

      store.remove(id);
      expect(store.items.map((e) => e.title), ['任务二']);
    });

    test('sorts pending first, done last, keeping insertion order', () {
      store.add('旧任务');
      store.add('新任务');
      store.toggle(store.items.first.id); // 完成「旧任务」
      store.add('第三个');

      expect(store.items.map((e) => e.title), ['新任务', '第三个', '旧任务']);
      expect(store.pendingCount, 2);
      expect(store.doneCount, 1);
    });

    test('round-trips through storage and tolerates corrupted data', () async {
      final prefs = await emptyPrefs();
      store.add('写测试');
      store.add('跑测试');
      store.toggle(store.items.first.id);
      await store.save(prefs);

      final restored = TodoStore();
      await restored.load(prefs);
      expect(restored.items.map((e) => e.title), ['跑测试', '写测试']);
      expect(restored.items.first.done, isFalse);
      expect(restored.items.last.done, isTrue);

      final broken = await emptyPrefs();
      // A blob written by an older, incompatible schema must not throw.
      await broken.setString('todos_v1', 'not-json{{{');
      final corrupted = TodoStore();
      await corrupted.load(broken);
      expect(corrupted.items, isEmpty);
    });

    test('update rewrites fields but refuses to blank the title', () {
      store.add('原始标题');
      final id = store.items.single.id;

      store.update(
        id,
        title: '新标题',
        priority: TodoPriority.high,
        description: '一些细节',
      );
      expect(store.items.single.title, '新标题');
      expect(store.items.single.priority, TodoPriority.high);
      expect(store.items.single.description, '一些细节');

      store.update(id, title: '   ', description: '只有描述变了');
      expect(store.items.single.title, '新标题');
      expect(store.items.single.description, '只有描述变了');
    });
  });

  group('subtasks', () {
    late TodoStore store;

    setUp(() async {
      store = TodoStore();
      await store.load(await emptyPrefs());
      store.add('重构设置模块');
    });

    String todoId() => store.items.single.id;

    test('adds, counts, toggles and removes sub-steps in place', () {
      store.addSubtask(todoId(), '拆依赖');
      store.addSubtask(todoId(), '写测试');
      store.addSubtask(todoId(), '删除我');
      store.addSubtask(todoId(), '   '); // blank titles are ignored

      expect(store.items.single.subtasks, hasLength(3));
      expect(store.items.single.hasSubtasks, isTrue);
      expect(store.items.single.doneSubtaskCount, 0);
      expect(store.items.single.subtasksComplete, isFalse);

      store.removeSubtask(todoId(), store.items.single.subtasks.last.id);
      expect(store.items.single.subtasks.map((s) => s.title), ['拆依赖', '写测试']);

      for (final subtask in store.items.single.subtasks.toList()) {
        store.toggleSubtask(todoId(), subtask.id);
      }
      expect(store.items.single.doneSubtaskCount, 2);
      expect(store.items.single.subtasksComplete, isTrue);
    });

    test('unknown ids are no-ops', () {
      store.addSubtask(todoId(), '一');
      final before = store.items.single.subtasks.length;

      store.addSubtask('no-such-todo', 'x');
      store.toggleSubtask('no-such-todo', 'x');
      store.toggleSubtask(todoId(), 'no-such-subtask');
      store.removeSubtask(todoId(), 'no-such-subtask');

      expect(store.items.single.subtasks, hasLength(before));
    });

    test('survive a persistence round-trip', () async {
      store.addSubtask(todoId(), '拆依赖');
      store.toggleSubtask(todoId(), store.items.single.subtasks.first.id);
      await store.save();

      final reloaded = TodoStore();
      await reloaded.load(await SharedPreferences.getInstance());

      expect(reloaded.items.single.subtasks.single.title, '拆依赖');
      expect(reloaded.items.single.subtasks.single.done, isTrue);
    });
  });

  test('toggle stamps completedAt and reopening clears it', () {
    final store = TodoStore()..add('一件事');
    final id = store.items.single.id;
    expect(store.items.single.completedAt, isNull);

    store.toggle(id);
    final stamped = store.items.single.completedAt;
    expect(stamped, isNotNull);

    store.toggle(id);
    expect(store.items.single.completedAt, isNull);

    store.toggle(id);
    expect(store.items.single.completedAt, isNotNull);
  });
}
