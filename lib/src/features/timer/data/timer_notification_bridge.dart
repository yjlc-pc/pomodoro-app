import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/pomodoro_timer.dart';

/// Keeps the Dart timer and Android's native notification/foreground service in
/// sync, and persists a timestamp snapshot so the countdown survives process
/// death.
///
/// - Dart -> native (`dev.pomodoro/native`): `updateTimer`, `stopTimer`,
///   `notifyPhaseComplete`, `requestNotificationPermission`.
/// - native -> Dart (`dev.pomodoro/events`): `onTimerAction` with
///   `pause` / `resume` / `skip` coming from the ongoing notification.
///
/// On non-Android hosts [enabled] is false: the snapshot is still persisted
/// (useful on desktop too), but no platform calls are made.
class TimerNotificationBridge {
  TimerNotificationBridge({
    required this.timer,
    required this.prefs,
    bool? enabled,
    MethodChannel nativeChannel = const MethodChannel('dev.pomodoro/native'),
    MethodChannel eventsChannel = const MethodChannel('dev.pomodoro/events'),
  }) : _enabled = enabled ?? _defaultEnabled,
       _native = nativeChannel,
       _events = eventsChannel;

  static const String snapshotKey = 'timer_snapshot_v1';

  static final bool _defaultEnabled = () {
    if (kIsWeb) return false;
    try {
      return defaultTargetPlatform == TargetPlatform.android;
    } catch (_) {
      return false;
    }
  }();

  final PomodoroTimer timer;
  final SharedPreferences prefs;
  final bool _enabled;
  final MethodChannel _native;
  final MethodChannel _events;

  String? _lastSignature;
  PomodoroPhase? _lastPhase;

  /// Reads the persisted snapshot, if any. Call before creating the bridge so
  /// the restored state is the one the bridge then syncs out.
  static PomodoroTimerSnapshot? loadSnapshot(SharedPreferences prefs) {
    final raw = prefs.getString(snapshotKey);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return PomodoroTimerSnapshot.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    if (_enabled) {
      _events.setMethodCallHandler(_handleNativeCall);
      try {
        await _native.invokeMethod<void>('requestNotificationPermission');
      } catch (_) {
        // Missing plugin in tests or permission already settled.
      }
    }
    timer.addListener(_onTimerChanged);
    _lastPhase = timer.phase;
    await _sync(force: true);
  }

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method != 'onTimerAction') return null;
    final action = call.arguments;
    if (action is! String) return null;
    switch (action) {
      case 'pause':
        timer.pause();
      case 'resume':
        timer.start();
      case 'skip':
        timer.skip();
    }
    return null;
  }

  void _onTimerChanged() {
    final phase = timer.phase;
    if (_lastPhase != null && _lastPhase != phase) {
      _lastPhase = phase;
      _notifyPhaseComplete(phase);
    }
    _sync();
  }

  void _notifyPhaseComplete(PomodoroPhase next) {
    if (!_enabled) return;
    final isBreak =
        next == PomodoroPhase.shortBreak || next == PomodoroPhase.longBreak;
    final title = isBreak ? '专注结束' : '休息结束';
    final body = isBreak ? '休息一下，切换一下注意力。' : '开始下一轮专注吧。';
    _native
        .invokeMethod<void>('notifyPhaseComplete', {
          'title': title,
          'body': body,
        })
        .catchError((_) {});
  }

  /// True once the session has actually started (running or paused part-way).
  /// A fresh idle timer has no notification to show.
  bool get _hasActiveSession =>
      timer.running || timer.remaining < timer.phaseDuration;

  String _signature() {
    final snapshot = timer.toSnapshot();
    return [
      snapshot.phase.name,
      snapshot.running,
      if (!snapshot.running) snapshot.remainingMs,
      snapshot.completedFocusSessions,
      snapshot.linkedTodoId ?? '',
    ].join('|');
  }

  Future<void> _sync({bool force = false}) async {
    final signature = _signature();
    if (!force && signature == _lastSignature) return;
    _lastSignature = signature;

    final snapshot = timer.toSnapshot();
    // Persist: running sessions store their wall-clock deadline, paused ones
    // their remaining milliseconds.
    try {
      await prefs.setString(snapshotKey, jsonEncode(snapshot.toJson()));
    } catch (_) {
      // Best effort; the in-memory timer keeps working.
    }

    if (!_enabled) return;
    try {
      if (!_hasActiveSession) {
        await _native.invokeMethod<void>('stopTimer');
        return;
      }
      await _native.invokeMethod<void>('updateTimer', {
        'title': timer.phase.title,
        'phaseLabel': timer.phase.label,
        'running': timer.running,
        'endAtMs': snapshot.endAtEpochMs ?? 0,
        'remainingMs': timer.remainingMilliseconds,
      });
    } catch (_) {
      // Native service unavailable (e.g. tests): persistence still happened.
    }
  }

  void dispose() {
    timer.removeListener(_onTimerChanged);
    if (_enabled) {
      try {
        _events.setMethodCallHandler(null);
      } catch (_) {}
    }
  }
}
