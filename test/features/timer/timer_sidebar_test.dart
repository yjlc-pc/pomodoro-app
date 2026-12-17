import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:pomodoro_app/l10n/app_localizations.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/core/widgets/animated_check.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:pomodoro_app/src/features/timer/presentation/timer_sidebar.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';

void main() {
  Future<TodoStore> pumpSidebar(WidgetTester tester, {TodoStore? store}) async {
    tester.view.physicalSize = const Size(600, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues(<String, Object>{});
    final todos = store ?? TodoStore();
    await todos.load(await SharedPreferences.getInstance());
    final timer = PomodoroTimer(
      const PomodoroSettings(focusMinutes: 25),
      clock: () => DateTime(2024, 1, 1, 12),
    );
    addTearDown(todos.dispose);
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: todos),
          ChangeNotifierProvider.value(value: timer),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: const Scaffold(body: TimerTodoSidebar()),
        ),
      ),
    );
    await tester.pump();
    return todos;
  }

  testWidgets('ticking settles into the completed tag cloud and can restore', (
    tester,
  ) async {
    final store = TodoStore()..add('写完报告');
    await pumpSidebar(tester, store: store);
    expect(find.text('1 项待办'), findsOneWidget);

    await tester.tap(find.byType(AnimatedCheck).first);
    await tester.pump(const Duration(milliseconds: 100));
    // Still held in the pending section while the check animation plays.
    expect(find.text('1 项待办'), findsOneWidget);
    expect(find.text('已完成 1'), findsNothing);

    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('0 项待办'), findsOneWidget);
    expect(find.text('已完成 1'), findsOneWidget);

    // The check on a completed tag restores it to the pending list.
    await tester.tap(find.byIcon(Icons.check_rounded).last);
    await tester.pump();
    expect(find.text('1 项待办'), findsOneWidget);
    expect(store.items.single.done, isFalse);
  });

  testWidgets('the completed header collapses and expands its tags', (
    tester,
  ) async {
    final store = TodoStore()..add('整理桌面');
    store.toggle(store.items.single.id);
    await pumpSidebar(tester, store: store);
    expect(find.text('已完成 1'), findsOneWidget);
    expect(find.text('整理桌面'), findsOneWidget);

    await tester.tap(find.text('已完成 1'));
    await tester.pumpAndSettle();
    expect(find.text('整理桌面'), findsNothing);

    await tester.tap(find.text('已完成 1'));
    await tester.pumpAndSettle();
    expect(find.text('整理桌面'), findsOneWidget);
  });
}
