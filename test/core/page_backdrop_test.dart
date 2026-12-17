@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/stats/domain/focus_stats_store.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/app/main_shell.dart';
import 'package:pomodoro_app/src/features/settings/domain/settings_controller.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:pomodoro_app/src/core/widgets/page_backdrop.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/silent_music.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

/// Smallest valid PNG: a single 1x1 transparent pixel.
///
/// The wallpaper path never needs a real photograph — what is under test is the
/// wiring (which theme role is replaced, at what opacity, only while set), not
/// image decoding.
const List<int> _onePixelPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

File _writePng(Directory dir) =>
    File('${dir.path}/wallpaper.png')..writeAsBytesSync(_onePixelPng);

Future<SettingsController> _controller() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  final controller = SettingsController();
  await controller.load(prefs);
  return controller;
}

Widget _shell(SettingsController settings, PomodoroTimer timer) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: timer),
      ChangeNotifierProvider<TodoStore>(create: (_) => TodoStore()),
      ChangeNotifierProvider<FocusStatsStore>(create: (_) => FocusStatsStore()),
      ChangeNotifierProvider.value(value: silentMusicController()),
      ChangeNotifierProvider.value(value: settings),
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

/// The effective theme the four pages paint with.
ThemeData _shellTheme(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(Scaffold).first));

PageBackdrop _backdrop(WidgetTester tester) =>
    tester.widget<PageBackdrop>(find.byType(PageBackdrop));

void main() {
  late Directory tmp;
  late PomodoroTimer timer;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('pomodoro_wallpaper');
    timer = PomodoroTimer(const PomodoroSettings());
  });

  tearDown(() {
    tmp.deleteSync(recursive: true);
    timer.dispose();
  });

  testWidgets('makes only the surface role transparent, and clears again', (
    tester,
  ) async {
    final settings = await _controller();
    addTearDown(settings.dispose);

    await tester.pumpWidget(_shell(settings, timer));
    await tester.pump();

    // Nothing set: the pages keep painting their own opaque surface.
    expect(find.byType(PageBackdrop), findsOneWidget);
    expect(_backdrop(tester).path, isNull);
    expect(_shellTheme(tester).colorScheme.surface, isNot(Colors.transparent));

    await settings.setBackgroundImage(_writePng(tmp).path);
    await tester.pump();

    final backdrop = _backdrop(tester);
    expect(backdrop.path, endsWith('wallpaper.png'));
    expect(backdrop.opacity, SettingsController.defaultBackgroundOpacity);

    final scheme = _shellTheme(tester).colorScheme;
    expect(scheme.surface, Colors.transparent);
    // Everything else keeps the opaque colour derived from the seed — that is
    // the point of the setting: cards, sheets and the nav bar stay solid.
    expect(scheme.surfaceContainer, isNot(Colors.transparent));
    expect(scheme.surfaceContainerHighest, isNot(Colors.transparent));
    expect(scheme.primary, isNot(Colors.transparent));
    expect(scheme.onSurface, isNot(Colors.transparent));

    await settings.setBackgroundImage(null);
    await tester.pump();
    expect(_shellTheme(tester).colorScheme.surface, isNot(Colors.transparent));
  });

  testWidgets('opacity defaults, clamps, and survives a restart', (
    tester,
  ) async {
    final first = await _controller();
    expect(
      first.backgroundOpacity,
      SettingsController.defaultBackgroundOpacity,
    );

    await first.setBackgroundImage(_writePng(tmp).path);
    await first.setBackgroundOpacity(1.8);
    expect(first.backgroundOpacity, 1.0);
    await first.setBackgroundOpacity(-3);
    expect(first.backgroundOpacity, 0.0);
    await first.setBackgroundOpacity(0.65);
    first.dispose();

    // Fresh controller over the same store: this is a restart.
    final prefs = await SharedPreferences.getInstance();
    final second = SettingsController();
    await second.load(prefs);
    addTearDown(second.dispose);

    expect(second.backgroundImagePath, endsWith('wallpaper.png'));
    expect(second.backgroundOpacity, 0.65);
    expect(second.hasBackground, isTrue);
  });
}
