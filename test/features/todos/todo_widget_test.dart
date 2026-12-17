import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/features/todos/presentation/todo_screen.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:pomodoro_app/src/core/widgets/animated_check.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/silent_music.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  const emptyHint = '还没有待办，在上面输入框写点什么';

  Future<void> pumpTodoScreen(
    WidgetTester tester, {
    TodoStore? todoStore,
    double width = 400,
    double height = 1200,
  }) async {
    // Tall viewport so the todo section is inside the lazily-built slivers.
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final store = todoStore ?? TodoStore();
    await store.load(await SharedPreferences.getInstance());

    final timer = PomodoroTimer(
      const PomodoroSettings(focusMinutes: 25),
      clock: () => DateTime(2024, 1, 1, 12),
    );
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider.value(value: timer),
          ChangeNotifierProvider<MusicController>(
            create: (_) => silentMusicController(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: const TodoScreen(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('shows an empty hint, then lists a todo added inline', (
    tester,
  ) async {
    await pumpTodoScreen(tester);
    expect(find.text(emptyHint), findsOneWidget);

    // No dialog: the field at the top of the list takes the title and Enter
    // commits it.
    await tester.enterText(find.byType(TextField), '完成报告');
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(find.text('完成报告'), findsOneWidget);
    expect(find.text(emptyHint), findsNothing);
    // The field empties itself and stays put for the next entry.
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('toggling sorts a todo below the pending ones; swiping deletes', (
    tester,
  ) async {
    final store = TodoStore()
      ..add('任务A')
      ..add('任务B');
    await pumpTodoScreen(tester, todoStore: store);
    expect(find.text('任务A'), findsOneWidget);

    await tester.tap(find.byType(AnimatedCheck).first);
    await tester.pumpAndSettle();
    expect(store.items.map((e) => e.title), ['任务B', '任务A']);
    expect(store.items.last.done, isTrue);

    await tester.drag(find.text('任务B'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(store.items.map((e) => e.title), ['任务A']);

    // The done entry is folded behind the header, so expand it to swipe it too.
    await tester.tap(find.text('已完成 1 项'));
    await tester.pumpAndSettle();
    await tester.drag(find.text('任务A'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(store.items, isEmpty);
    expect(find.text(emptyHint), findsOneWidget);
  });

  testWidgets('narrow renders a list, wide renders a card grid', (
    tester,
  ) async {
    final store = TodoStore();
    for (var i = 0; i < 8; i++) {
      store.add('任务$i');
    }

    await pumpTodoScreen(tester, todoStore: store);
    expect(find.byType(AnimatedCheck), findsWidgets);
    expect(find.byType(Card), findsNothing);

    // The card is what distinguishes the two layouts; both use AnimatedCheck.
    await pumpTodoScreen(tester, todoStore: store, width: 1200);
    expect(find.byType(AnimatedCheck), findsWidgets);
    expect(find.byType(Card), findsWidgets);
  });

  testWidgets('completed todos collapse behind a header, and expand on tap', (
    tester,
  ) async {
    final store = TodoStore()
      ..add('未完成的事')
      ..add('已经做完的事');
    store.toggle(store.items[1].id);

    await pumpTodoScreen(tester, todoStore: store);
    expect(find.text('未完成的事'), findsOneWidget);
    expect(find.text('已经做完的事'), findsNothing);
    expect(find.text('已完成 1 项'), findsOneWidget);

    await tester.tap(find.text('已完成 1 项'));
    await tester.pumpAndSettle();
    expect(find.text('已经做完的事'), findsOneWidget);

    await tester.tap(find.text('收起已完成'));
    await tester.pumpAndSettle();
    expect(find.text('已经做完的事'), findsNothing);

    // Expansion is intentionally not persisted. Unmounting first is what a
    // restart actually looks like, since pumping an identical tree would reuse
    // the existing State.
    await tester.tap(find.text('已完成 1 项'));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await pumpTodoScreen(tester, todoStore: store);
    await tester.pumpAndSettle();
    expect(find.text('已经做完的事'), findsNothing);
  });

  testWidgets('wide layout folds done todos behind the same header', (
    tester,
  ) async {
    final store = TodoStore()..add('未完成的事');
    await pumpTodoScreen(tester, todoStore: store, width: 1200);
    expect(find.textContaining('已完成'), findsNothing);

    // The grid uses the same collapsible done section as the list, so a
    // finished todo starts behind the header and is revealed on tap.
    final done = TodoStore()
      ..add('未完成的事')
      ..add('已经做完的事');
    done.toggle(done.items[1].id);
    await pumpTodoScreen(tester, todoStore: done, width: 1200);
    expect(find.text('已完成 1 项'), findsOneWidget);
    expect(find.text('已经做完的事'), findsNothing);

    await tester.tap(find.text('已完成 1 项'));
    await tester.pumpAndSettle();
    expect(find.text('已经做完的事'), findsOneWidget);
  });

  testWidgets(
    'wide done cards hide description, dim more, and fold away after 30 days',
    (tester) async {
      final recent = TodoStore()
        ..add('未完成的事')
        ..add('刚做完的事');
      final recentId = recent.items[1].id;
      recent.toggle(recentId);
      recent.update(recentId, description: '不该出现在已完成卡片里的描述');

      await pumpTodoScreen(tester, todoStore: recent, width: 1200);
      expect(find.text('已完成 1 项'), findsOneWidget);
      await tester.tap(find.text('已完成 1 项'));
      await tester.pumpAndSettle();
      expect(find.text('刚做完的事'), findsOneWidget);
      expect(find.textContaining('不该出现在已完成卡片里的描述'), findsNothing);
      // The whole done card is dimmed (0.5), unlike narrow rows.
      expect(
        find.byWidgetPredicate((w) => w is Opacity && w.opacity == 0.5),
        findsOneWidget,
      );

      // Same todo with a completion date 31 days ago: archived from wide view.
      final old = DateTime.now().subtract(const Duration(days: 31));
      final raw = [for (final item in recent.items) item.toJson()];
      raw.firstWhere((e) => e['title'] == '刚做完的事')['completedAt'] = old
          .toIso8601String();
      SharedPreferences.setMockInitialValues({'todos_v1': jsonEncode(raw)});
      final oldStore = TodoStore();
      await oldStore.load(await SharedPreferences.getInstance());
      await pumpTodoScreen(tester, todoStore: oldStore, width: 1200);
      expect(find.text('刚做完的事'), findsNothing);
      expect(find.textContaining('已完成'), findsNothing);
    },
  );
}
