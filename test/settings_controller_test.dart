import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/settings/domain/settings_controller.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  Future<SharedPreferences> emptyPrefs() => prefsWith({});

  test(
    'loads defaults, then every persisted value, dropping the orphaned key',
    () async {
      final fresh = SettingsController();
      await fresh.load(await emptyPrefs());
      expect(fresh.settings, const PomodoroSettings());

      final prefs = await prefsWith({
        'focus_minutes': 45,
        'short_break_minutes': 8,
        'long_break_minutes': 20,
        'sessions_before_long_break': 3,
        'auto_start_breaks': true,
        'auto_start_focus': true,
        'sound_enabled': false,
        'always_on_screen': true,
      });
      final loaded = SettingsController();
      await loaded.load(prefs);

      expect(loaded.settings.focusMinutes, 45);
      expect(loaded.settings.shortBreakMinutes, 8);
      expect(loaded.settings.longBreakMinutes, 20);
      expect(loaded.settings.sessionsBeforeLongBreak, 3);
      expect(loaded.settings.autoStartBreaks, isTrue);
      expect(loaded.settings.autoStartFocus, isTrue);
      expect(loaded.settings.soundEnabled, isFalse);
      // A key from a feature that no longer exists is cleaned up on load.
      expect(prefs.containsKey('always_on_screen'), isFalse);
    },
  );

  test('update notifies only on a real change and writes through', () async {
    final prefs = await emptyPrefs();
    final controller = SettingsController();
    await controller.load(prefs);
    var notified = 0;
    controller.addListener(() => notified++);

    await controller.update(controller.settings.copyWith(focusMinutes: 40));
    await controller.update(controller.settings); // no-op
    expect(controller.settings.focusMinutes, 40);
    expect(notified, 1);
    expect(prefs.getInt('focus_minutes'), 40);

    await controller.update(
      controller.settings.copyWith(
        longBreakMinutes: 30,
        sessionsBeforeLongBreak: 6,
        soundEnabled: false,
      ),
    );
    expect(prefs.getInt('long_break_minutes'), 30);
    expect(prefs.getInt('sessions_before_long_break'), 6);
    expect(prefs.getBool('sound_enabled'), isFalse);

    // A restart reads the same values back.
    final restarted = SettingsController();
    await restarted.load(prefs);
    expect(restarted.settings.sessionsBeforeLongBreak, 6);
    expect(restarted.settings.longBreakMinutes, 30);

    // Listeners see the new value, which is how the live timer gets updated.
    final seen = <int>[];
    controller.addListener(() => seen.add(controller.settings.focusMinutes));
    await controller.update(controller.settings.copyWith(focusMinutes: 60));
    await controller.update(controller.settings.copyWith(focusMinutes: 15));
    expect(seen, [60, 15]);
  });

  test('background: image and opacity persist, clamp, and clear', () async {
    final prefs = await emptyPrefs();
    final controller = SettingsController();
    await controller.load(prefs);

    expect(controller.hasBackground, isFalse);
    expect(
      controller.backgroundOpacity,
      SettingsController.defaultBackgroundOpacity,
    );

    await controller.setBackgroundImage('/tmp/wall.png');
    expect(controller.hasBackground, isTrue);
    expect(prefs.getString('background_image_path'), '/tmp/wall.png');

    await controller.setBackgroundOpacity(1.8);
    expect(controller.backgroundOpacity, 1.0);
    await controller.setBackgroundOpacity(-3);
    expect(controller.backgroundOpacity, 0.0);
    await controller.setBackgroundOpacity(0.65);

    final restarted = SettingsController();
    await restarted.load(prefs);
    expect(restarted.backgroundImagePath, '/tmp/wall.png');
    expect(restarted.backgroundOpacity, 0.65);

    await controller.setBackgroundImage(null);
    expect(controller.hasBackground, isFalse);
    expect(prefs.containsKey('background_image_path'), isFalse);
    expect(
      controller.backgroundOpacity,
      0.65,
      reason: 'clearing the image keeps the chosen strength',
    );
  });

  test('does not persist before load has run', () async {
    final prefs = await emptyPrefs();
    final controller = SettingsController();

    await controller.update(controller.settings.copyWith(focusMinutes: 33));
    await controller.setBackgroundImage('/tmp/wall.png');
    await controller.setBackgroundOpacity(0.8);

    expect(controller.settings.focusMinutes, 33);
    expect(controller.hasBackground, isTrue);
    expect(controller.backgroundOpacity, 0.8);
    expect(prefs.getInt('focus_minutes'), isNull);
    expect(prefs.containsKey('background_image_path'), isFalse);
  });
}
