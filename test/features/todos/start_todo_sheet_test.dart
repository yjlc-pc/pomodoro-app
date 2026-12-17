import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/todos/presentation/start_todo_sheet.dart';
import 'package:provider/provider.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

/// Collects what the sheet returns; `null` after a dismissal.
class _Result {
  StartTodoChoice? value;
  bool settled = false;
}

void main() {
  /// Opens the sheet from a host button and records what it returns.
  Future<_Result> openSheet(WidgetTester tester, TodoStore store) async {
    final result = _Result();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: store,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: FilledButton(
                  onPressed: () async {
                    result.value = await showModalBottomSheet<StartTodoChoice>(
                      context: context,
                      showDragHandle: true,
                      builder: (_) => const StartTodoSheet(),
                    );
                    result.settled = true;
                  },
                  child: const Text('开始'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('开始'));
    await tester.pumpAndSettle();
    return result;
  }

  testWidgets('lists unfinished todos only; dismissing returns null', (
    tester,
  ) async {
    final store = TodoStore()
      ..add('写周报')
      ..add('修复登录 bug')
      ..add('已完成任务');
    store.toggle(store.items.last.id);

    final result = await openSheet(tester, store);
    expect(result.settled, isFalse, reason: 'the sheet is still open');
    expect(find.text('关联到哪个待办？'), findsOneWidget);
    expect(find.text('写周报'), findsOneWidget);
    expect(find.text('修复登录 bug'), findsOneWidget);
    expect(find.text('已完成任务'), findsNothing);

    // Tapping the barrier returns null: the caller must not start.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(result.settled, isTrue);
    expect(result.value, isNull);
  });

  testWidgets('picking a todo returns StartWithTodo carrying its id', (
    tester,
  ) async {
    final store = TodoStore()
      ..add('写周报')
      ..add('修复登录 bug');
    final id = store.items.first.id;

    final result = await openSheet(tester, store);
    await tester.tap(find.text('写周报'));
    await tester.pumpAndSettle();

    expect(result.value, isA<StartWithTodo>());
    expect((result.value! as StartWithTodo).id, id);
  });

  testWidgets('an empty store explains itself and still allows a bare start', (
    tester,
  ) async {
    final result = await openSheet(tester, TodoStore());

    expect(find.text('没有未完成的待办，直接开始就好'), findsOneWidget);
    await tester.tap(find.text('不关联待办'));
    await tester.pumpAndSettle();

    expect(result.value, isA<StartWithoutTodo>());
  });
}
