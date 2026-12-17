import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/stats/domain/focus_stats_store.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/app/main_shell.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:pomodoro_app/src/features/timer/presentation/active_timer_capsule.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/silent_music.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  late DateTime now;
  DateTime clock() => now;

  setUp(() {
    now = DateTime(2024, 1, 1, 12, 0, 0);
  });

  PomodoroTimer makeTimer() {
    final timer = PomodoroTimer(
      const PomodoroSettings(focusMinutes: 25),
      clock: clock,
    );
    addTearDown(timer.dispose);
    return timer;
  }

  testWidgets(
    'only exists while running, and tapping it returns to the timer',
    (tester) async {
      final timer = makeTimer();
      var tapped = false;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: timer,
          child: MaterialApp(
            locale: const Locale('zh'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light(),
            home: Scaffold(
              body: ActiveTimerCapsule(onTap: () => tapped = true),
            ),
          ),
        ),
      );
      expect(find.textContaining('专注'), findsNothing);

      timer.start();
      await tester.pump();
      expect(find.text('专注 25:00'), findsOneWidget);

      now = now.add(const Duration(minutes: 5));
      timer.tick();
      await tester.pump();
      expect(find.text('专注 20:00'), findsOneWidget);

      await tester.tap(find.byType(ActiveTimerCapsule));
      expect(tapped, isTrue);

      timer.pause(); // stop the periodic ticker before the test ends
      await tester.pump();
      expect(find.textContaining('专注'), findsNothing);
    },
  );

  // MainShell reads SettingsController as nullable, so this shell deliberately
  // omits it — the state must not throw when the provider is absent.
  Widget shell(PomodoroTimer timer) {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: timer),
        ChangeNotifierProvider.value(value: TodoStore()),
        ChangeNotifierProvider.value(value: FocusStatsStore()),
        ChangeNotifierProvider<MusicController>(
          create: (_) => silentMusicController(),
        ),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        theme: AppTheme.light(),
        home: const MainShell(),
      ),
    );
  }

  int navIndex(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  testWidgets(
    'MainShell: rail when wide, bar when narrow, capsule across tabs',
    (tester) async {
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final timer = makeTimer();

      // Narrow (< 840): bottom NavigationBar.
      tester.view.physicalSize = const Size(600, 800);
      await tester.pumpWidget(shell(timer));
      await tester.pump();
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      // Wide (>= 840): left NavigationRail.
      tester.view.physicalSize = const Size(1200, 800);
      await tester.pumpWidget(shell(timer));
      await tester.pump();
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      tester.view.physicalSize = const Size(600, 800);
      await tester.pumpWidget(shell(timer));
      await tester.pump();

      // Switch to the todo tab, scoped to the bar so the TodoScreen title inside
      // the IndexedStack cannot match.
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('待办'),
        ),
      );
      await tester.pumpAndSettle();
      expect(navIndex(tester), 1);
      expect(find.textContaining('专注'), findsNothing);

      // Starting the timer on another tab floats the capsule above the content.
      timer.start();
      await tester.pump();
      expect(find.text('专注 25:00'), findsOneWidget);

      await tester.tap(find.text('专注 25:00'));
      await tester.pump();
      expect(navIndex(tester), 0);

      timer.pause(); // stop the periodic ticker before the test ends
    },
  );
}
