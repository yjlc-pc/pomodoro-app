import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'desktop_window.dart';
import 'legacy_prefs_migration.dart';
import '../core/audio/chime_player.dart';
import '../features/music/domain/music_controller.dart';
import '../features/music/platform/android_native.dart';
import '../features/music/platform/music_audio_handler.dart';
import '../features/settings/domain/settings_controller.dart';
import '../features/stats/domain/focus_stats_store.dart';
import '../features/timer/data/timer_notification_bridge.dart';
import '../features/timer/domain/pomodoro_timer.dart';
import '../features/todos/domain/todo_store.dart';

/// Creates the long-lived application services, wires their cross-cutting
/// side effects (stats recording, phase chime/haptics, Android notifications,
/// audio_service) and returns them in one bundle.
class AppServices {
  const AppServices({
    required this.timer,
    required this.settingsController,
    required this.todoStore,
    required this.statsStore,
    required this.chimePlayer,
    required this.musicController,
  });

  final PomodoroTimer timer;
  final SettingsController settingsController;
  final TodoStore todoStore;
  final FocusStatsStore statsStore;
  final ChimePlayer chimePlayer;
  final MusicController musicController;

  static Future<AppServices> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final settingsController = SettingsController();
    await settingsController.load(prefs);
    final timer = PomodoroTimer(settingsController.settings);
    // The controller is the single source of truth; the timer follows it.
    // Neither side holds a reference to the other beyond this listener.
    settingsController.addListener(
      () => timer.applySettings(settingsController.settings),
    );
    final todoStore = TodoStore();
    await todoStore.load(prefs);
    final statsStore = FocusStatsStore();
    await statsStore.load(prefs);
    // Persist every naturally-completed focus into the daily stats store.
    timer.onFocusCompleted = (completed) {
      statsStore.record(DateTime.now(), completed.inMinutes);
    };
    // The chime is a notification and stays independent of the music player:
    // SoLoud synthesizes it, so it works even with an empty library.
    final chimePlayer = ChimePlayer();
    await chimePlayer.init();
    // Music owns its own persisted library and writes through on every change.
    final musicController = MusicController();
    await musicController.init(prefs);
    // Announce every phase transition — completed or skipped — so the chime
    // the settings screen offers is really wired to the timer.
    timer.onPhaseChanged = (_) {
      if (settingsController.settings.soundEnabled) chimePlayer.playChime();
      // Vibration is a second, silent channel for when the chime is off or the
      // device is muted. Desktop has no haptic hardware, so only ask on mobile.
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
        case TargetPlatform.iOS:
          HapticFeedback.mediumImpact();
        case _:
          break;
      }
    };

    if (AndroidNative.isAndroid) {
      try {
        await AudioService.init(
          builder: () => MusicAudioHandler(musicController),
          config: const AudioServiceConfig(
            androidNotificationChannelId: 'dev.pomodoro.music',
            androidNotificationChannelName: '专注音乐',
            androidNotificationOngoing: false,
            androidStopForegroundOnPause: true,
          ),
        );
      } catch (e) {
        debugPrint('audio_service init failed: $e');
      }
    }

    // Restore an in-flight countdown after a process restart, now that all the
    // observers (stats, chime, haptics) are wired.
    final restoredTimer = TimerNotificationBridge.loadSnapshot(prefs);
    if (restoredTimer != null) {
      timer.restoreSnapshot(restoredTimer);
    }
    final timerBridge = TimerNotificationBridge(
      timer: timer,
      prefs: prefs,
      enabled: AndroidNative.isAndroid,
    );
    await timerBridge.init();

    return AppServices(
      timer: timer,
      settingsController: settingsController,
      todoStore: todoStore,
      statsStore: statsStore,
      chimePlayer: chimePlayer,
      musicController: musicController,
    );
  }
}

/// Entry point used by [main]: prepares platform services and starts the app.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDesktopWindow();
  await migrateLegacyLinuxPrefs();
  final services = await AppServices.initialize();
  runApp(PomodoroApp(services: services));
}
