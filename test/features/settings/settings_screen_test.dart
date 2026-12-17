import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/features/settings/presentation/settings_screen.dart';
import 'package:pomodoro_app/src/features/settings/domain/settings_controller.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/silent_music.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  late DateTime now;

  Future<PomodoroTimer> pumpSettings(
    WidgetTester tester, {
    PomodoroSettings settings = const PomodoroSettings(focusMinutes: 25),
    Map<String, Object> stored = const <String, Object>{},
  }) async {
    now = DateTime(2024, 1, 1, 12);
    SharedPreferences.setMockInitialValues(stored);
    final prefs = await SharedPreferences.getInstance();

    final timer = PomodoroTimer(settings, clock: () => now);
    addTearDown(timer.dispose);
    final controller = SettingsController();
    addTearDown(controller.dispose);
    await controller.load(prefs);
    // Mirror main()'s wiring: the page only ever talks to the controller.
    controller.addListener(() => timer.applySettings(controller.settings));

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: timer),
          ChangeNotifierProvider.value(value: controller),
          // The page always renders the music section.
          ChangeNotifierProvider<MusicController>(
            create: (_) => silentMusicController(),
          ),
        ],
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pump();
    return timer;
  }

  testWidgets('dragging the focus slider stays put and applies the change', (
    tester,
  ) async {
    final timer = await pumpSettings(tester);
    final prefs = await SharedPreferences.getInstance();

    // The focus-duration slider is the first one on the page.
    final slider = find.byType(Slider).first;
    final before = tester.widget<Slider>(slider).value;
    await tester.drag(slider, const Offset(60, 0));
    await tester.pumpAndSettle();

    // Regression: saving used to Navigator.pop() the screen away on every
    // change, closing settings after a single slider touch.
    expect(find.text('设置'), findsOneWidget);
    expect(timer.settings.focusMinutes, greaterThan(before.round()));
    expect(prefs.getInt('focus_minutes'), timer.settings.focusMinutes);
  });

  testWidgets('the sound switch persists without leaving the page', (
    tester,
  ) async {
    final timer = await pumpSettings(
      tester,
      settings: const PomodoroSettings(focusMinutes: 25, soundEnabled: true),
    );
    final prefs = await SharedPreferences.getInstance();

    await tester.scrollUntilVisible(find.text('提示音'), 100);
    await tester.tap(find.text('提示音'));
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    expect(timer.settings.soundEnabled, isFalse);
    expect(prefs.getBool('sound_enabled'), isFalse);
  });

  testWidgets('the appearance section picks a wallpaper at 40% by default', (
    tester,
  ) async {
    final timer = await pumpSettings(tester);
    final controller = tester
        .element(find.byType(SettingsScreen))
        .read<SettingsController>();
    final wallpaper = File('${Directory.systemTemp.path}/pomodoro_none.png');

    await tester.scrollUntilVisible(find.text('外观'), 120);

    // Nothing chosen yet: the row says so and the slider is inert.
    expect(find.text('未设置'), findsOneWidget);
    expect(tester.widget<Slider>(find.byType(Slider).last).onChanged, isNull);

    await controller.setBackgroundImage(wallpaper.path);
    await tester.pumpAndSettle();

    expect(find.text('pomodoro_none.png'), findsOneWidget);
    expect(find.text('移除'), findsOneWidget);
    expect(
      controller.backgroundOpacity,
      SettingsController.defaultBackgroundOpacity,
    );

    // The opacity slider is live now, and clearing restores "未设置".
    await tester.tap(find.text('移除'));
    await tester.pumpAndSettle();
    expect(find.text('未设置'), findsOneWidget);
    expect(timer.running, isFalse);
  });
}
