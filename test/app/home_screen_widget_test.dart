import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/features/timer/presentation/timer_screen.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:provider/provider.dart';

import '../support/silent_music.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  late DateTime now;
  DateTime clock() => now;

  Future<PomodoroTimer> pumpTimerScreen(
    WidgetTester tester, {
    PomodoroSettings settings = const PomodoroSettings(
      focusMinutes: 25,
      shortBreakMinutes: 5,
    ),
    TodoStore? todoStore,
  }) async {
    now = DateTime(2024, 1, 1, 12);
    final timer = PomodoroTimer(settings, clock: clock);
    addTearDown(timer.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: timer),
          ChangeNotifierProvider.value(value: todoStore ?? TodoStore()),
          ChangeNotifierProvider.value(value: silentMusicController()),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: TimerScreen(onOpenSettings: () {}),
        ),
      ),
    );
    await tester.pump();
    return timer;
  }

  testWidgets('starts on focus at full duration and skips to the short break', (
    tester,
  ) async {
    final timer = await pumpTimerScreen(tester);
    expect(find.text('25:00'), findsOneWidget);
    // Idle the ring states when this round would end, flagged as approximate:
    // nothing is ticking yet, so the clock is only right as it is drawn.
    expect(find.text('约 12:25 结束'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.skip_next));
    await tester.pumpAndSettle();

    expect(timer.phase, PomodoroPhase.shortBreak);
    expect(find.text('05:00'), findsOneWidget);
    // Skipping does not move the clock, so the break ends five minutes from
    // 12:00 — not from the focus phase's nominal end.
    expect(find.text('约 12:05 结束'), findsOneWidget);
  });

  testWidgets('the main button starts at once, without asking about todos', (
    tester,
  ) async {
    final timer = await pumpTimerScreen(tester);
    expect(find.text('开始专注'), findsOneWidget);

    await tester.tap(find.text('开始专注'));
    await tester.pump();

    expect(timer.running, isTrue);
    expect(timer.linkedTodoId, isNull);
    expect(find.text('暂停'), findsOneWidget);

    // Let a few seconds pass, then pause: the button must say it resumes.
    now = now.add(const Duration(seconds: 3));
    timer.tick();
    await tester.pump();

    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(timer.running, isFalse);
    expect(find.text('继续'), findsOneWidget);
  });

  testWidgets('the todo chip links a todo and shows its title', (tester) async {
    final store = TodoStore()..add('写周报');
    final timer = await pumpTimerScreen(tester, todoStore: store);

    await tester.tap(find.text('关联待办'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('写周报'));
    await tester.pumpAndSettle();

    expect(timer.linkedTodoId, store.items.first.id);
    // Shown on the chip, next to the button that will start the session.
    expect(find.text('写周报'), findsOneWidget);
    expect(timer.running, isFalse);

    await tester.tap(find.text('开始专注'));
    await tester.pump();
    expect(timer.running, isTrue);
    expect(timer.linkedTodoId, store.items.first.id);
    timer.pause(); // stop the periodic ticker before the test ends
  });

  testWidgets('reset restores the full duration; completing focus switches to '
      'rest without auto-start', (tester) async {
    final timer = await pumpTimerScreen(tester);

    timer.start();
    now = now.add(const Duration(seconds: 5));
    timer.tick();
    await tester.pump();
    expect(find.text('24:55'), findsOneWidget);

    // Reset asks first when there is time on the clock, same as the R key.
    await tester.tap(find.byIcon(Icons.replay));
    await tester.pumpAndSettle();
    expect(find.text('作废本轮？'), findsOneWidget);
    await tester.tap(find.text('作废'));
    await tester.pumpAndSettle();
    expect(timer.remaining, const Duration(minutes: 25));
    expect(find.text('25:00'), findsOneWidget);

    // Drive focus to completion, advancing the injected clock and the widget
    // tree's fake clock in lockstep.
    timer.start();
    for (var i = 0; i < 300; i++) {
      now = now.add(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));
    }

    expect(timer.phase, PomodoroPhase.shortBreak);
    // Regression: the UI must hear about the phase change even though
    // autoStartBreaks is off, otherwise it freezes on the focus phase.
    expect(find.text('约 12:30 结束'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);
  });
}
