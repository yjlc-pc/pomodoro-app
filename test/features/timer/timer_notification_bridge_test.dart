import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_settings.dart';
import 'package:pomodoro_app/src/features/timer/domain/pomodoro_timer.dart';
import 'package:pomodoro_app/src/features/timer/data/timer_notification_bridge.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const settings = PomodoroSettings(
    focusMinutes: 25,
    shortBreakMinutes: 5,
    longBreakMinutes: 15,
    sessionsBeforeLongBreak: 4,
  );

  group('PomodoroTimerSnapshot', () {
    late DateTime now;
    DateTime clock() => now;

    setUp(() {
      now = DateTime(2024, 1, 1, 12, 0, 0);
    });

    test('running snapshot keeps the wall-clock deadline across restore', () {
      final original = PomodoroTimer(settings, clock: clock);
      addTearDown(original.dispose);
      original.start();
      now = now.add(const Duration(minutes: 5));
      original.tick();
      original.linkTodo('todo-1');

      final snapshot = original.toSnapshot();
      final encoded = snapshot.toJson();
      final decoded = PomodoroTimerSnapshot.fromJson(encoded)!;

      // 10 minutes pass while the process is gone.
      now = now.add(const Duration(minutes: 10));
      final restored = PomodoroTimer(settings, clock: clock);
      addTearDown(restored.dispose);
      restored.restoreSnapshot(decoded);

      expect(restored.phase, PomodoroPhase.focus);
      expect(restored.running, isTrue);
      expect(restored.remaining, const Duration(minutes: 10));
      expect(restored.linkedTodoId, 'todo-1');

      now = now.add(const Duration(minutes: 10));
      restored.tick();
      expect(restored.phase, PomodoroPhase.shortBreak);
      expect(restored.running, isFalse);
    });

    test('paused snapshot restores remaining time without running', () {
      final original = PomodoroTimer(settings, clock: clock);
      addTearDown(original.dispose);
      original.start();
      now = now.add(const Duration(seconds: 40));
      original.tick();
      original.pause();

      final restored = PomodoroTimer(settings, clock: clock);
      addTearDown(restored.dispose);
      restored.restoreSnapshot(original.toSnapshot());

      expect(restored.running, isFalse);
      expect(restored.remaining, const Duration(minutes: 24, seconds: 20));
    });

    test('deadline passed while away completes the focus exactly once', () {
      final original = PomodoroTimer(settings, clock: clock);
      addTearDown(original.dispose);
      original.start();
      final snapshot = original.toSnapshot();

      now = now.add(const Duration(minutes: 30));
      final restored = PomodoroTimer(settings, clock: clock);
      addTearDown(restored.dispose);
      final completed = <Duration>[];
      final phases = <PomodoroPhase>[];
      restored.onFocusCompleted = completed.add;
      restored.onPhaseChanged = phases.add;
      restored.restoreSnapshot(snapshot);

      expect(completed, hasLength(1));
      expect(phases, [PomodoroPhase.shortBreak]);
      expect(restored.phase, PomodoroPhase.shortBreak);
      expect(restored.completedFocusSessions, 1);
      expect(restored.remaining, const Duration(minutes: 5));
    });
  });

  group('TimerNotificationBridge', () {
    late DateTime now;
    DateTime clock() => now;
    late SharedPreferences prefs;
    late List<MethodCall> calls;

    setUp(() async {
      now = DateTime(2024, 1, 1, 12, 0, 0);
      SharedPreferences.setMockInitialValues(<String, Object>{});
      prefs = await SharedPreferences.getInstance();
      calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.pomodoro/native'),
            (call) async {
              calls.add(call);
              return null;
            },
          );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('dev.pomodoro/native'),
            null,
          );
    });

    Future<TimerNotificationBridge> makeBridge(PomodoroTimer timer) async {
      final bridge = TimerNotificationBridge(
        timer: timer,
        prefs: prefs,
        enabled: true,
        nativeChannel: const MethodChannel('dev.pomodoro/native'),
        eventsChannel: const MethodChannel('dev.pomodoro/events'),
      );
      await bridge.init();
      addTearDown(bridge.dispose);
      calls.clear();
      return bridge;
    }

    test('start syncs running state and persists snapshot', () async {
      final timer = PomodoroTimer(settings, clock: clock);
      addTearDown(timer.dispose);
      await makeBridge(timer);

      timer.start();
      await pumpEventQueue();

      final update = calls.lastWhere((c) => c.method == 'updateTimer');
      final args = update.arguments as Map;
      expect(args['running'], isTrue);
      expect(args['title'], '保持专注');
      expect(args['phaseLabel'], '专注');
      expect(args['endAtMs'], now.millisecondsSinceEpoch + 25 * 60 * 1000);

      final loaded = TimerNotificationBridge.loadSnapshot(prefs);
      expect(loaded, isNotNull);
      expect(loaded!.running, isTrue);
      expect(loaded.endAtEpochMs, args['endAtMs']);
    });

    test('pause updates remaining; reset stops the notification', () async {
      final timer = PomodoroTimer(settings, clock: clock);
      addTearDown(timer.dispose);
      await makeBridge(timer);
      timer.start();
      now = now.add(const Duration(seconds: 12));
      timer.tick();
      await pumpEventQueue();
      calls.clear();

      timer.pause();
      await pumpEventQueue();
      final paused = calls.lastWhere((c) => c.method == 'updateTimer');
      final args = paused.arguments as Map;
      expect(args['running'], isFalse);
      expect(
        args['remainingMs'],
        const Duration(minutes: 24, seconds: 48).inMilliseconds,
      );

      calls.clear();
      timer.reset();
      await pumpEventQueue();
      expect(calls.any((c) => c.method == 'stopTimer'), isTrue);
    });

    test('native notification actions drive the timer', () async {
      final timer = PomodoroTimer(settings, clock: clock);
      addTearDown(timer.dispose);
      await makeBridge(timer);
      timer.start();
      await pumpEventQueue();

      Future<void> sendAction(String action) async {
        final data = const StandardMethodCodec().encodeMethodCall(
          MethodCall('onTimerAction', action),
        );
        await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .handlePlatformMessage('dev.pomodoro/events', data, (_) {});
        await pumpEventQueue();
      }

      await sendAction('pause');
      expect(timer.running, isFalse);

      await sendAction('resume');
      expect(timer.running, isTrue);

      await sendAction('skip');
      expect(timer.phase, PomodoroPhase.shortBreak);
    });

    test('phase transition posts an alert notification', () async {
      final timer = PomodoroTimer(settings, clock: clock);
      addTearDown(timer.dispose);
      await makeBridge(timer);
      timer.start();
      await pumpEventQueue();
      calls.clear();

      timer.skip();
      await pumpEventQueue();
      final alert = calls.where((c) => c.method == 'notifyPhaseComplete');
      expect(alert, hasLength(1));
      expect((alert.first.arguments as Map)['title'], '专注结束');
    });
  });
}
