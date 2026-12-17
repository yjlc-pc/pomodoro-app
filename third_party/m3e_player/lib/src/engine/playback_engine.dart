import 'package:flutter/widgets.dart';

import '../models/engine_capabilities.dart';
import '../models/media_item.dart';

/// The seam between the player UI and the actual media backend.
///
/// `m3e_player` ships an optional `media_kit` implementation, but **nothing in
/// this package depends on it**. Hosts that already own a playback stack
/// (`just_audio`, `video_player`, an AVPlayer bridge, a remote/CAST session…)
/// implement this interface and keep their existing audio session, DRM, cache
/// or native plugins:
///
/// ```dart
/// class MyEngine extends PlaybackEngine {
///   @override
///   Future<void> open(MediaItem item, {Duration? startAt}) { ... }
///   // …
/// }
///
/// M3EPlayerScope(
///   controller: PlayerController(MyEngine()),
///   child: myApp,
/// )
/// ```
///
/// Contract notes for implementers:
/// * All `Future`s must complete (never throw) for unsupported operations that
///   are already gated by [capabilities]; throwing surfaces as a player error.
/// * Streams must be broadcast and must not emit after [dispose].
/// * [open] replaces whatever was playing; it does not queue.
abstract class PlaybackEngine {
  /// Called once before the first [open]. Do native/plugin init here.
  Future<void> initialize();

  /// Loads [item] and starts playback (the controller decides whether to
  /// actually start — see `PlayerController.autoPlay`).
  Future<void> open(MediaItem item, {Duration? startAt});

  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> setVolume(double volume);
  Future<void> setRate(double rate);

  /// Current playback position. Must emit immediately on subscription with the
  /// latest known value so a freshly built UI is never stuck at zero.
  Stream<Duration> get positionStream;

  /// Total duration; `Duration.zero` when unknown or live.
  Stream<Duration> get durationStream;

  Stream<bool> get playingStream;

  /// True while the demuxer/decoder is starved.
  Stream<bool> get bufferingStream;

  /// Emits `true` once when the current item reaches its end.
  Stream<bool> get completedStream;

  /// Emits when the engine fails; the controller maps this to an error state.
  Stream<Object> get errorStream;

  /// Static description of what this engine supports.
  EngineCapabilities get capabilities;

  /// Optional video output. Returning `null` tells the player to render
  /// artwork/placeholder instead — and lets a host inject its own surface via
  /// `M3EPlayerVideoBuilder` without touching the engine.
  Widget? buildVideoSurface(BuildContext context) => null;

  /// Releases native resources. The engine is unusable afterwards.
  Future<void> dispose();
}

/// Optional mixin for engines that can report a probed duration at [open] time
/// without waiting for the duration stream to emit.
mixin DurationHintingEngine on PlaybackEngine {
  /// Last duration reported by the underlying backend, if known synchronously.
  Duration? get durationHint => null;
}

/// A ready-to-use engine that plays nothing.
///
/// Useful for widget tests, previews, and as a superclass: it satisfies the
/// whole [PlaybackEngine] contract with silent no-ops so a subclass only has to
/// override what it genuinely supports.
class NoopPlaybackEngine implements PlaybackEngine {
  NoopPlaybackEngine({this.capabilitiesOverride});

  final EngineCapabilities? capabilitiesOverride;

  final _position = Stream<Duration>.empty();
  final _duration = Stream<Duration>.empty();
  final _playing = Stream<bool>.value(false);
  final _buffering = Stream<bool>.value(false);
  final _completed = Stream<bool>.empty();
  final _error = Stream<Object>.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<void> open(MediaItem item, {Duration? startAt}) async {}

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> setRate(double rate) async {}

  @override
  Stream<Duration> get positionStream => _position;

  @override
  Stream<Duration> get durationStream => _duration;

  @override
  Stream<bool> get playingStream => _playing;

  @override
  Stream<bool> get bufferingStream => _buffering;

  @override
  Stream<bool> get completedStream => _completed;

  @override
  Stream<Object> get errorStream => _error;

  @override
  EngineCapabilities get capabilities =>
      capabilitiesOverride ?? const EngineCapabilities();

  @override
  Widget? buildVideoSurface(BuildContext context) => null;

  @override
  Future<void> dispose() async {}
}
