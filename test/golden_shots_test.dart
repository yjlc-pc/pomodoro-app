// Generates reference screenshots for visual review.
//
// Nothing here is a regression gate. PNG rendering differs between machines
// (font rasterisation, GPU/skia build), so a plain golden assertion turns every
// Flutter upgrade into a wall of false failures. The `matchesGoldenFile` call
// below is therefore gated behind GOLDEN_WRITE, which makes it the *writer*,
// not an assertion: on a normal `flutter test` run this file only builds the
// tree and checks it does not throw. The PNGs are reference images to look at,
// regenerated on demand —
//
//   GOLDEN_WRITE=1 flutter test --update-goldens test/golden_shots_test.dart
//
// (`--update-goldens` is required: without it the writer compares and fails on
// any pixel difference instead of overwriting.) Reviewed side by side, not as
// an automatic gate.
//
// The wrist viewport is logical 160x160 (320px @ dpr 2); it exists to check the
// wrist branch of MainShell (icon rail nav, no app bar).
//
// Known limitation: flutter_tester rasterises shadows *without blur*, so every
// elevated surface (Card at elevation 1, FAB at elevation 6) shows as a hard
// dark outline instead of a soft shadow. Verified by rendering the same tree
// with elevation 0 — the outlines vanish. These images are therefore only
// trustworthy for layout, spacing, colour and typography, NOT for elevation or
// shadow appearance; judge those on the real device.
@TestOn('vm')
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/features/stats/domain/focus_stats_store.dart';
import 'package:pomodoro_app/src/features/todos/domain/todo_store.dart';
import 'package:pomodoro_app/src/app/main_shell.dart';
import 'package:pomodoro_app/src/features/settings/domain/settings_controller.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

/// Whether to write PNGs. Read from the environment rather than a
/// `--dart-define`, which does not reach the test isolate.
final bool _write = Platform.environment['GOLDEN_WRITE'] == '1';

/// One window to render: logical size, device pixel ratio, and whether the
/// width lands in [MainShell]'s wrist branch.
class _Viewport {
  const _Viewport({
    required this.width,
    required this.height,
    required this.dpr,
    required this.wrist,
  });

  /// Logical width.
  final double width;

  /// Logical height.
  final double height;

  final double dpr;

  final bool wrist;
}

/// Compacts, medium and expanded widths, plus a wrist-sized window.
const List<_Viewport> _viewports = <_Viewport>[
  _Viewport(width: 390, height: 900, dpr: 1.0, wrist: false),
  _Viewport(width: 840, height: 900, dpr: 1.0, wrist: false),
  _Viewport(width: 1440, height: 900, dpr: 1.0, wrist: false),
  _Viewport(width: 160, height: 160, dpr: 2.0, wrist: true),
];

/// Destinations in [MainShell] order.
const List<String> _destinations = <String>['计时', '待办', '统计', '历史'];

/// Taps the navigation affordance for `label`.
///
/// Wide layouts show the destination labels as text; the wrist branch renders
/// a 36dp icon rail whose items carry a tooltip instead.
Future<void> selectDestination(
  WidgetTester tester,
  String label, {
  required bool wrist,
}) async {
  final finder = wrist ? find.byTooltip(label).last : find.text(label).last;
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  late DateTime now;
  DateTime clock() => now;

  setUpAll(_loadFonts);

  setUp(() {
    now = DateTime(2024, 1, 1, 12, 0, 0);
    SharedPreferences.setMockInitialValues({});
  });

  /// Deterministic state so the screenshots are comparable run to run: a
  /// timer partway through a focus session, a mix of done and pending todos,
  /// and three weeks of history.
  Future<List<Widget>> buildApp() async {
    final prefs = await SharedPreferences.getInstance();

    final timer = PomodoroTimer(
      const PomodoroSettings(
        focusMinutes: 25,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        sessionsBeforeLongBreak: 4,
      ),
      clock: clock,
    );
    timer.start();
    now = now.add(const Duration(minutes: 6, seconds: 24));
    timer.tick();
    // Pause again right away: the screenshot only needs the remaining time to
    // read as part-way through a session, and a live periodic ticker would be
    // still pending when the widget tree is torn down.
    timer.pause();
    addTearDown(timer.dispose);

    final todoStore = TodoStore();
    await todoStore.load(prefs);
    todoStore
      ..add('重构设置模块')
      ..add('写周报')
      ..add('给妈回电话')
      ..add('买咖啡豆');
    todoStore.toggle(todoStore.items[3].id);
    addTearDown(todoStore.dispose);

    final stats = FocusStatsStore(clock: clock);
    await stats.load(prefs);
    for (var day = 1; day <= 21; day++) {
      await stats.record(DateTime(2023, 12, 11 + day), day.isEven ? 50 : 100);
    }
    addTearDown(stats.dispose);

    final settings = SettingsController();
    await settings.load(prefs);
    addTearDown(settings.dispose);

    // No libmpv in the test VM: the no-op engine keeps the screenshots
    // deterministic and device-free.
    final music = MusicController(
      player: PlayerController(NoopPlaybackEngine()),
    );
    addTearDown(music.dispose);

    Widget app({required Brightness brightness}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: timer),
        ChangeNotifierProvider.value(value: todoStore),
        ChangeNotifierProvider.value(value: stats),
        ChangeNotifierProvider.value(value: music),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        // The app bundles its own face, so the real themes are already
        // what the screenshots should show.
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: brightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        home: const MainShell(),
      ),
    );

    return [
      for (final brightness in Brightness.values) app(brightness: brightness),
    ];
  }

  testWidgets('capture every screen at every width, in both brightnesses', (
    tester,
  ) async {
    final apps = await buildApp();

    for (final brightness in Brightness.values) {
      for (final viewport in _viewports) {
        tester.view.physicalSize = Size(
          viewport.width * viewport.dpr,
          viewport.height * viewport.dpr,
        );
        tester.view.devicePixelRatio = viewport.dpr;

        for (var index = 0; index < _destinations.length; index++) {
          final label = _destinations[index];
          await tester.pumpWidget(apps[brightness.index]);
          await tester.pumpAndSettle();

          await selectDestination(tester, label, wrist: viewport.wrist);

          final tone = brightness == Brightness.dark ? 'dark' : 'light';
          final name = 'shots/${label}_${viewport.width.round()}w_$tone.png';

          if (_write) {
            await expectLater(find.byType(MainShell), matchesGoldenFile(name));
          }
        }
      }
    }
    tester.view.reset();
  });
}

/// Icons must be registered under this exact family name: it is baked into
/// every [IconData] the Material library defines.
const String _iconFamily = 'MaterialIcons';

/// The three weights the app bundles, in the order `pubspec.yaml` declares them.
///
/// `flutter_tester` loads no fonts on its own: without this every glyph renders
/// as .notdef ("tofu") - icons, digits and Chinese alike - and the screenshots
/// are useless for reviewing typography, which is most of what this app shows.
///
/// Both the text face and the icons come from the same sources the shipped app
/// uses: the text from this package's own declared assets, the icons from the
/// Flutter SDK's material_fonts artifact. Nothing is substituted from the host,
/// so a screenshot can no longer disagree with the real app because the machine
/// happened to have Liberation Sans or Droid Sans Fallback installed.
const List<String> _appFontAssets = <String>[
  'assets/fonts/HarmonyOS_Sans_SC_Regular.ttf',
  'assets/fonts/HarmonyOS_Sans_SC_Medium.ttf',
  'assets/fonts/HarmonyOS_Sans_SC_Bold.ttf',
];

/// Directory holding the SDK's bundled Material Icons font.
///
/// Walks up from the running binary (which lives at
/// `.../bin/cache/artifacts/engine/[platform]/flutter_tester`) looking for
/// `artifacts/material_fonts`, rather than
/// hard-coding a path or assuming a fixed depth — the depth of the test
/// runner inside the SDK cache is not a stable thing to depend on.
String? _materialFontsDir() {
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    final candidate = Directory('${dir.path}/artifacts/material_fonts');
    if (candidate.existsSync()) return candidate.path;
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  return null;
}

Future<void> _loadFonts() async {
  final iconsDir = _materialFontsDir();
  if (iconsDir != null) {
    await _loadFirstAvailable(<String>[
      '$iconsDir/MaterialIcons-Regular.otf',
    ], _iconFamily);
  } else {
    debugPrint('WARNING: material_fonts not found; icons will be tofu.');
  }

  // One FontLoader per family, with all bundled weights added to it: the
  // typefaces carry their own weight metadata, so `FontWeight.w500` and `w700`
  // resolve to the Medium and Bold files instead of being synthesised.
  final loader = FontLoader(AppTheme.fontFamily);
  var loaded = 0;
  for (final asset in _appFontAssets) {
    try {
      loader.addFont(rootBundle.load(asset));
      loaded++;
    } catch (e) {
      debugPrint('could not queue $asset: $e');
    }
  }
  if (loaded == 0) {
    debugPrint('WARNING: no bundled font loaded; screenshots will be tofu.');
    return;
  }
  await loader.load();
}

Future<void> _loadFirstAvailable(List<String> candidates, String family) async {
  for (final path in candidates) {
    final file = File(path);
    if (!file.existsSync()) continue;
    try {
      final bytes = await file.readAsBytes();
      final loader = FontLoader(family)
        ..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)));
      await loader.load();
      return;
    } catch (e) {
      debugPrint('could not load $family from $path: $e');
    }
  }
  debugPrint(
    'WARNING: no font loaded for family "$family"; '
    'screenshots will show tofu for that script.',
  );
}
