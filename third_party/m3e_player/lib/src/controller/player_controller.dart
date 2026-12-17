import 'dart:async';

import 'package:flutter/foundation.dart';

import '../engine/playback_engine.dart';
import '../models/engine_capabilities.dart';
import '../models/media_item.dart';

/// Playback order semantics.
enum PlayerRepeatMode {
  /// Stop at the end of the queue.
  off,

  /// Replay the whole queue forever.
  all,

  /// Replay the current item forever.
  one,
}

/// Coarse lifecycle state of the controller.
enum PlayerPhase {
  /// Nothing loaded.
  idle,

  /// `open()` is in flight.
  loading,

  /// Loaded and paused.
  paused,

  /// Loaded and playing (or buffering to resume).
  playing,

  /// Reached the end of the last item with repeat off.
  completed,

  /// The engine reported an error; see [PlayerController.error].
  error,
}

/// Headless playback state machine — the public API of the module.
///
/// This is deliberately a plain [ChangeNotifier] with no UI dependencies and no
/// [BuildContext]: hosts embed it in their own widgets, drive it from a service
/// object, or expose it over a platform channel. The shipped
/// widgets (`M3EMiniPlayer`, `M3EPlayerPage`, `M3EPlayerSheet`) are thin views
/// over this object.
///
/// ```dart
/// final controller = PlayerController(engine);
/// await controller.initialize();
/// await controller.setQueue(items, startIndex: 0);
/// ```
class PlayerController extends ChangeNotifier {
  PlayerController(
    this.engine, {
    this.autoPlay = true,
    this.initialVolume = 1.0,
    List<MediaItem> queue = const [],
  }) : _queue = List<MediaItem>.of(queue);

  /// The backing backend. Swappable by constructing a new controller.
  final PlaybackEngine engine;

  /// Whether [setQueue]/[open] start playback immediately.
  final bool autoPlay;

  /// Volume applied on [initialize].
  final double initialVolume;

  final List<MediaItem> _queue;
  List<StreamSubscription<dynamic>> _subs = const [];
  bool _initialized = false;
  bool _disposed = false;

  // ------------------------------------------------------------------- state
  PlayerPhase _phase = PlayerPhase.idle;
  int _index = 0;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  bool _buffering = false;
  double _volume = 1.0;
  double _rate = 1.0;
  PlayerRepeatMode _repeat = PlayerRepeatMode.off;
  bool _shuffle = false;
  Object? _error;
  EngineCapabilities _capabilities = const EngineCapabilities();

  /// Current lifecycle phase.
  PlayerPhase get phase => _phase;

  /// The queue. Unmodifiable; mutate through [setQueue], [addToQueue], etc.
  List<MediaItem> get queue => List<MediaItem>.unmodifiable(_queue);

  /// Index of the current item within [queue] (`-1` when empty).
  int get index => _queue.isEmpty ? -1 : _index;

  /// The item currently loaded, or `null`.
  MediaItem? get current =>
      (index >= 0 && index < _queue.length) ? _queue[_index] : null;

  Duration get position => _position;
  Duration get duration => _duration;
  bool get isPlaying => _playing;
  bool get isBuffering => _buffering;
  double get volume => _volume;
  double get rate => _rate;
  PlayerRepeatMode get repeatMode => _repeat;
  bool get shuffleEnabled => _shuffle;
  Object? get error => _error;
  EngineCapabilities get capabilities => _capabilities;

  /// `0.0`–`1.0` playback progress; `0` for unknown/live durations.
  double get progress {
    if (_duration.inMilliseconds <= 0) return 0;
    final p = _position.inMilliseconds / _duration.inMilliseconds;
    return p.isNaN ? 0 : p.clamp(0.0, 1.0);
  }

  /// Remaining time; `Duration.zero` when duration is unknown.
  Duration get remaining {
    if (_duration.inMilliseconds <= 0) return Duration.zero;
    final r = _duration - _position;
    return r.isNegative ? Duration.zero : r;
  }

  bool get hasNext =>
      _queue.length > 1 &&
      (index < _queue.length - 1 || _repeat == PlayerRepeatMode.all);
  bool get hasPrevious => _queue.length > 1;

  // ------------------------------------------------------------- lifecycle

  /// Connects to the engine and applies [initialVolume]. Idempotent.
  Future<void> initialize() async {
    if (_initialized || _disposed) return;
    await engine.initialize();
    _capabilities = engine.capabilities;
    _volume = initialVolume.clamp(0.0, 1.0);
    if (_capabilities.canSetVolume) {
      await engine.setVolume(_volume);
    }
    _subs = [
      engine.positionStream.listen(_onPosition),
      engine.durationStream.listen(_onDuration),
      engine.playingStream.listen(_onPlaying),
      engine.bufferingStream.listen(_onBuffering),
      engine.completedStream.listen(_onCompleted),
      engine.errorStream.listen(_onError),
    ];
    _initialized = true;
    _notify();
  }

  // --------------------------------------------------------------- queue ops

  /// Replaces the queue and, when non-empty, opens [startIndex].
  Future<void> setQueue(List<MediaItem> items, {int startIndex = 0}) async {
    _queue
      ..clear()
      ..addAll(items);
    if (_queue.isEmpty) {
      _index = 0;
      _phase = PlayerPhase.idle;
      _position = Duration.zero;
      _duration = Duration.zero;
      _playing = false;
      _notify();
      return;
    }
    _index = startIndex.clamp(0, _queue.length - 1);
    await _openCurrent();
  }

  /// Appends [items] to the queue without disturbing playback.
  void addToQueue(List<MediaItem> items) {
    if (items.isEmpty) return;
    _queue.addAll(items);
    _notify();
  }

  /// Inserts [item] right after the current one.
  void playNext(MediaItem item) {
    _queue.insert(index < 0 ? 0 : index + 1, item);
    _notify();
  }

  /// Opens a single item, replacing the queue with just that item.
  Future<void> open(MediaItem item, {Duration? startAt}) async {
    _queue
      ..clear()
      ..add(item);
    _index = 0;
    await _openCurrent(startAt: startAt);
  }

  /// Jumps to [position] in the queue and opens it.
  Future<void> jumpTo(int position) async {
    if (_queue.isEmpty) return;
    _index = position.clamp(0, _queue.length - 1);
    await _openCurrent();
  }

  /// Removes the item at [position], keeping the current item playing.
  void removeAt(int position) {
    if (position < 0 || position >= _queue.length) return;
    _queue.removeAt(position);
    if (_queue.isEmpty) {
      _index = 0;
      _phase = PlayerPhase.idle;
      _notify();
      return;
    }
    if (position < _index) _index--;
    if (_index >= _queue.length) _index = _queue.length - 1;
    _notify();
  }

  /// Clears the queue and stops playback.
  Future<void> clearQueue() async {
    _queue.clear();
    _index = 0;
    _phase = PlayerPhase.idle;
    _position = Duration.zero;
    _duration = Duration.zero;
    _playing = false;
    _error = null;
    await engine.pause();
    _notify();
  }

  Future<void> _openCurrent({Duration? startAt}) async {
    final item = current;
    if (item == null) return;
    _error = null;
    _phase = PlayerPhase.loading;
    _position = startAt ?? Duration.zero;
    _duration = item.duration ?? Duration.zero;
    _notify();

    try {
      await engine.open(item, startAt: startAt);
      if (_disposed) return;
      if (_capabilities.canSetVolume) await engine.setVolume(_volume);
      if (_capabilities.canSetRate && _rate != 1.0) await engine.setRate(_rate);
      if (autoPlay) {
        await engine.play();
      } else {
        _phase = PlayerPhase.paused;
        _notify();
      }
    } catch (e) {
      _onError(e);
    }
  }

  // ----------------------------------------------------------- transport ops

  Future<void> play() async {
    if (current == null) return;
    _error = null;
    await engine.play();
  }

  Future<void> pause() => engine.pause();

  /// Play/pause toggle.
  Future<void> togglePlayPause() => _playing ? pause() : play();

  Future<void> seek(Duration position) async {
    if (!_capabilities.canSeek) return;
    final clamped = position < Duration.zero
        ? Duration.zero
        : (_duration > Duration.zero && position > _duration
              ? _duration
              : position);
    _position = clamped;
    _notify();
    await engine.seek(clamped);
  }

  /// Seeks by [fraction] of the duration (used by the progress bar).
  Future<void> seekToFraction(double fraction) {
    if (_duration.inMilliseconds <= 0) return Future.value();
    return seek(
      Duration(
        milliseconds: (_duration.inMilliseconds * fraction.clamp(0.0, 1.0))
            .round(),
      ),
    );
  }

  Future<void> next() => _advance(forward: true);

  Future<void> previous() async {
    // Standard behaviour: restart the track if we are past 3 seconds.
    if (_position > const Duration(seconds: 3) && _capabilities.canSeek) {
      await seek(Duration.zero);
      return;
    }
    await _advance(forward: false);
  }

  Future<void> _advance({required bool forward}) async {
    if (_queue.isEmpty) return;
    if (_shuffle && _queue.length > 1) {
      final candidates = List<int>.generate(_queue.length, (i) => i)
        ..remove(_index);
      candidates.shuffle();
      _index = candidates.first;
      await _openCurrent();
      return;
    }
    if (forward) {
      if (_index < _queue.length - 1) {
        _index++;
      } else if (_repeat == PlayerRepeatMode.all) {
        _index = 0;
      } else {
        return;
      }
    } else {
      if (_index > 0) {
        _index--;
      } else if (_repeat == PlayerRepeatMode.all) {
        _index = _queue.length - 1;
      } else {
        return;
      }
    }
    await _openCurrent();
  }

  // ------------------------------------------------------------------ knobs

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    _notify();
    if (_capabilities.canSetVolume) await engine.setVolume(_volume);
  }

  Future<void> setRate(double value) async {
    _rate = value;
    _notify();
    if (_capabilities.canSetRate) await engine.setRate(value);
  }

  void setRepeatMode(PlayerRepeatMode mode) {
    _repeat = mode;
    _notify();
  }

  /// Cycles off → all → one → off.
  void cycleRepeatMode() {
    _repeat = switch (_repeat) {
      PlayerRepeatMode.off => PlayerRepeatMode.all,
      PlayerRepeatMode.all => PlayerRepeatMode.one,
      PlayerRepeatMode.one => PlayerRepeatMode.off,
    };
    _notify();
  }

  void setShuffle(bool value) {
    _shuffle = value;
    _notify();
  }

  // --------------------------------------------------------------- listeners

  void _onPosition(Duration value) {
    _position = value;
    if (_phase == PlayerPhase.loading) {
      _phase = _playing ? PlayerPhase.playing : PlayerPhase.paused;
    }
    _notify();
  }

  void _onDuration(Duration value) {
    if (value.inMilliseconds > 0) {
      _duration = value;
      _notify();
    }
  }

  void _onPlaying(bool value) {
    _playing = value;
    // Nothing loaded: the engine may still emit `false` (e.g. during
    // clearQueue), but the controller is idle and must stay idle.
    if (current == null) {
      _notify();
      return;
    }
    if (_phase != PlayerPhase.error) {
      // A `true` here means audio is genuinely flowing, so it also resolves the
      // loading phase — otherwise a slow engine would leave the UI stuck on a
      // spinner until the first position tick.
      _phase = value
          ? PlayerPhase.playing
          : (_phase == PlayerPhase.loading
                ? PlayerPhase.loading
                : PlayerPhase.paused);
    }
    _notify();
  }

  void _onBuffering(bool value) {
    _buffering = value;
    _notify();
  }

  void _onCompleted(bool value) async {
    if (!value) return;
    if (_repeat == PlayerRepeatMode.one && _capabilities.canSeek) {
      await seek(Duration.zero);
      await engine.play();
      return;
    }
    if (_index < _queue.length - 1 ||
        _repeat == PlayerRepeatMode.all ||
        _shuffle) {
      await _advance(forward: true);
    } else {
      _phase = PlayerPhase.completed;
      _playing = false;
      _notify();
    }
  }

  void _onError(Object error) {
    _error = error;
    _phase = PlayerPhase.error;
    _playing = false;
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Idempotent: safe to call from both the owning widget's `dispose` and a
  /// host's teardown path. Disposing the engine is also guarded, since a
  /// controller may own an engine that a host disposed first.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
    _subs = const [];
    unawaited(engine.dispose());
    super.dispose();
  }
}
