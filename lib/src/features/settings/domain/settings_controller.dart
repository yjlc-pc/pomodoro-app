import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../timer/domain/pomodoro_settings.dart';

/// Owns the live [PomodoroSettings] and persists every change.
///
/// This replaces the former `SettingsStore`, which was a stateless pair of
/// load/save helpers that each caller had to wire up itself. That setup made it
/// easy to update the timer without persisting (or the reverse), and it left
/// [PomodoroSettings.soundEnabled] as a write-only flag nothing ever read.
///
/// [update] is the only way to change settings: it swaps the live value,
/// notifies listeners, then writes through to storage. [main] connects a
/// listener that forwards the new value to the running timer, so neither side
/// knows about the other.
class SettingsController extends ChangeNotifier {
  SettingsController({PomodoroSettings? initial})
    : _settings = initial ?? const PomodoroSettings();

  static const _kFocus = 'focus_minutes';
  static const _kShortBreak = 'short_break_minutes';
  static const _kLongBreak = 'long_break_minutes';
  static const _kSessions = 'sessions_before_long_break';
  static const _kAutoBreaks = 'auto_start_breaks';
  static const _kAutoFocus = 'auto_start_focus';
  static const _kSound = 'sound_enabled';
  static const _kBackgroundPath = 'background_image_path';
  static const _kBackgroundOpacity = 'background_image_opacity';

  /// The opacity a freshly picked wallpaper starts at: strong enough to be
  /// unmistakably the chosen picture, light enough that the M3 text roles on
  /// top of it still meet contrast.
  static const double defaultBackgroundOpacity = 0.4;

  PomodoroSettings _settings;
  String? _backgroundImagePath;
  double _backgroundOpacity = defaultBackgroundOpacity;
  SharedPreferences? _prefs;

  /// The settings currently in effect.
  PomodoroSettings get settings => _settings;

  /// Absolute path of the wallpaper shown behind the app's pages, or null for
  /// none.
  ///
  /// Kept out of [PomodoroSettings] on purpose: that class is consumed by the
  /// timer (`applySettings` restarts nothing but re-reads every field) and
  /// compares by value, so wallpaper state there would make cosmetic changes
  /// look like timing changes.
  String? get backgroundImagePath => _backgroundImagePath;

  /// How opaque the wallpaper is, in `0.0..1.0`.
  double get backgroundOpacity => _backgroundOpacity;

  /// Whether a wallpaper should currently be painted.
  bool get hasBackground => _backgroundImagePath != null;

  /// Reads persisted settings, falling back to defaults for missing or
  /// malformed values. Safe to call before [update]; persistence only becomes
  /// active once [load] has run.
  Future<void> load(SharedPreferences prefs) async {
    _prefs = prefs;
    _settings = PomodoroSettings(
      focusMinutes: prefs.getInt(_kFocus) ?? 25,
      shortBreakMinutes: prefs.getInt(_kShortBreak) ?? 5,
      longBreakMinutes: prefs.getInt(_kLongBreak) ?? 15,
      sessionsBeforeLongBreak: prefs.getInt(_kSessions) ?? 4,
      autoStartBreaks: prefs.getBool(_kAutoBreaks) ?? false,
      autoStartFocus: prefs.getBool(_kAutoFocus) ?? false,
      soundEnabled: prefs.getBool(_kSound) ?? true,
    );
    // `always_on_screen` backed a setting that had no UI and no consumer; drop
    // the stale key on read rather than leaving orphaned storage behind.
    try {
      await prefs.remove('always_on_screen');
    } catch (_) {
      // Best-effort cleanup.
    }
    _backgroundImagePath = prefs.getString(_kBackgroundPath);
    _backgroundOpacity =
        prefs.getDouble(_kBackgroundOpacity)?.clamp(0.0, 1.0) ??
        defaultBackgroundOpacity;
    notifyListeners();
  }

  /// Replaces the live settings, notifies listeners and writes through.
  ///
  /// A no-op when [next] is identical to the current value, so redundant calls
  /// (a slider re-emitting its value, for instance) do not churn storage.
  Future<void> update(PomodoroSettings next) async {
    if (next == _settings) return;
    _settings = next;
    notifyListeners();
    await _persist();
  }

  /// Switches the wallpaper, or clears it when [path] is null.
  Future<void> setBackgroundImage(String? path) async {
    if (path == _backgroundImagePath) return;
    _backgroundImagePath = path;
    notifyListeners();
    await _persistBackground();
  }

  /// Rescales the wallpaper. Values outside `0.0..1.0` are clamped rather than
  /// rejected, so a stray drag at the end of the track cannot blank the image.
  Future<void> setBackgroundOpacity(double opacity) async {
    final next = opacity.clamp(0.0, 1.0);
    if (next == _backgroundOpacity) return;
    _backgroundOpacity = next;
    notifyListeners();
    await _persistBackground();
  }

  Future<void> _persistBackground() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final path = _backgroundImagePath;
      if (path == null) {
        await prefs.remove(_kBackgroundPath);
      } else {
        await prefs.setString(_kBackgroundPath, path);
      }
      await prefs.setDouble(_kBackgroundOpacity, _backgroundOpacity);
    } catch (_) {
      // Best-effort persistence: the in-memory value stays authoritative.
    }
  }

  Future<void> _persist() async {
    final prefs = _prefs;
    if (prefs == null) return;
    final s = _settings;
    try {
      await prefs.setInt(_kFocus, s.focusMinutes);
      await prefs.setInt(_kShortBreak, s.shortBreakMinutes);
      await prefs.setInt(_kLongBreak, s.longBreakMinutes);
      await prefs.setInt(_kSessions, s.sessionsBeforeLongBreak);
      await prefs.setBool(_kAutoBreaks, s.autoStartBreaks);
      await prefs.setBool(_kAutoFocus, s.autoStartFocus);
      await prefs.setBool(_kSound, s.soundEnabled);
    } catch (_) {
      // Best-effort persistence: the in-memory value stays authoritative.
    }
  }
}
