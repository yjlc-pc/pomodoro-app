import 'dart:async';
import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:media_kit/media_kit.dart' as mk;

/// [PlaybackEngine] backed by `package:media_kit`.
///
/// ## Why this is audio-first
///
/// `media_kit` is pure FFI: it loads the system's `libmpv` at runtime and ships
/// no native build steps, so it compiles anywhere Flutter does. Drawing video
/// frames, however, requires `media_kit_video`, whose Linux build hard-requires
/// the mpv development headers via `pkg-config mpv`. On machines without them
/// (no root to install) that package cannot compile.
///
/// So this adapter covers **audio** on every platform out of the box. For video,
/// hosts have two options:
///
/// 1. Add `media_kit_video` + `media_kit_libs_video` to their own pubspec (their
///    build environment needs the mpv dev headers on Linux) and hand
///    [videoSurfaceBuilder] a `Video` widget.
/// 2. Implement their own [PlaybackEngine] — nothing in `m3e_player` requires
///    media_kit.
class MediaKitEngine implements PlaybackEngine {
  MediaKitEngine({
    this.libmpv,
    this.videoSurfaceBuilder,
    mk.PlayerConfiguration configuration = const mk.PlayerConfiguration(),
    EngineCapabilities capabilities = const EngineCapabilities(),
    bool autoLoadSubtitles = false,
  }) : _configuration = configuration,
       _autoLoadSubtitles = autoLoadSubtitles,
       _capabilities = capabilities;

  /// Explicit path to `libmpv`, e.g. `/usr/lib64/libmpv.so.2`.
  ///
  /// When null, media_kit probes `LIBMPV_LIBRARY_PATH` and then the platform's
  /// standard library names.
  final String? libmpv;

  /// Optional hook that returns a video widget. Called from
  /// [buildVideoSurface] when non-null.
  final Widget Function(BuildContext context, mk.Player player)?
  videoSurfaceBuilder;

  final mk.PlayerConfiguration _configuration;
  final bool _autoLoadSubtitles;
  final EngineCapabilities _capabilities;

  mk.Player? _player;
  final StreamController<Duration> _position = StreamController.broadcast();
  final StreamController<Duration> _duration = StreamController.broadcast();
  final StreamController<bool> _playing = StreamController.broadcast();
  final StreamController<bool> _buffering = StreamController.broadcast();
  final StreamController<bool> _completed = StreamController.broadcast();
  final StreamController<Object> _errors = StreamController.broadcast();
  final List<StreamSubscription<dynamic>> _subs = [];
  bool _disposed = false;

  /// The underlying media_kit player, for advanced use (`setAudioTrack`, …).
  /// `null` until [initialize] completes.
  mk.Player? get player => _player;

  @override
  EngineCapabilities get capabilities => _capabilities.copyWith(
    hasVideo: _capabilities.hasVideo && videoSurfaceBuilder != null,
  );

  /// libmpv dereferences the C numeric locale when formatting the values handed
  /// to `mpv_set_option_string`. Under a locale such as `zh_CN.UTF-8`, whose
  /// numeric convention is not `C`, mpv's own initialisation fails and
  /// `mpv_create()` returns a null handle — which then segfaults on first use
  /// (see the `Non-C locale detected. This is not supported.` warning mpv
  /// prints). The Flutter embedder does not normalise this, and it cannot be
  /// fixed from Dart-level APIs, so patch `LC_NUMERIC` before loading libmpv.
  ///
  /// Doing it here rather than telling hosts to set an env var is the
  /// difference between "works out of the box" and "mysterious crash on a
  /// Chinese desktop".
  static void _forceCNumericLocale() {
    if (!Platform.isLinux) return;
    try {
      const lcNumeric = 1; // glibc <locale.h>: LC_NUMERIC == 1
      final setlocale = DynamicLibrary.process()
          .lookupFunction<
            Pointer<Utf8> Function(Int32 category, Pointer<Utf8> locale),
            Pointer<Utf8> Function(int category, Pointer<Utf8> locale)
          >('setlocale');
      final c = 'C'.toNativeUtf8();
      final result = setlocale(lcNumeric, c);
      calloc.free(c);
      if (result != nullptr) {
        debugPrint('m3e_player_media_kit: LC_NUMERIC set to C for libmpv');
      }
    } catch (e) {
      debugPrint('m3e_player_media_kit: could not normalise LC_NUMERIC ($e)');
    }
  }

  @override
  Future<void> initialize() async {
    if (_player != null) return;
    _forceCNumericLocale();
    mk.MediaKit.ensureInitialized(libmpv: libmpv);
    final player = mk.Player(configuration: _configuration);
    _player = player;
    if (!_autoLoadSubtitles) {
      // mpv's default (`sub-auto=fuzzy`) matches sidecar subtitle files by
      // name stem. A music folder holding `Song.flac` next to `Song.lrc`
      // therefore makes mpv report `Can not open external file Song.lrc`,
      // because its bundled ffmpeg cannot parse LRC — and media_kit turns
      // every `file` error into [errorStream], which surfaces as a playback
      // failure even though audio plays fine. An audio-first engine has no
      // use for text/cover subtitles, so switch the search off.
      final platform = player.platform;
      if (platform is mk.NativePlayer) {
        unawaited(platform.setProperty('sub-auto', 'no'));
      }
    }
    _subs.addAll([
      player.stream.position.listen((v) => _add(_position, v)),
      player.stream.duration.listen((v) => _add(_duration, v)),
      player.stream.playing.listen((v) => _add(_playing, v)),
      player.stream.buffering.listen((v) => _add(_buffering, v)),
      player.stream.completed.listen((v) => _add(_completed, v)),
      player.stream.error.listen((e) => _add(_errors, e)),
    ]);
  }

  @override
  Future<void> open(MediaItem item, {Duration? startAt}) async {
    final player = _player;
    if (player == null)
      throw StateError('MediaKitEngine.initialize() was not awaited');
    await player.open(mk.Media(item.uri), play: false);
    if (startAt != null && startAt > Duration.zero) {
      await player.seek(startAt);
    }
  }

  @override
  Future<void> play() async => _player?.play();

  @override
  Future<void> pause() async => _player?.pause();

  @override
  Future<void> seek(Duration position) async => _player?.seek(position);

  @override
  Future<void> setVolume(double volume) async =>
      _player?.setVolume(volume * 100);

  @override
  Future<void> setRate(double rate) async => _player?.setRate(rate);

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Stream<Duration> get durationStream => _duration.stream;

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Stream<bool> get bufferingStream => _buffering.stream;

  @override
  Stream<bool> get completedStream => _completed.stream;

  @override
  Stream<Object> get errorStream => _errors.stream;

  @override
  Widget? buildVideoSurface(BuildContext context) {
    final player = _player;
    final builder = videoSurfaceBuilder;
    if (player == null || builder == null) return null;
    return builder(context, player);
  }

  void _add<T>(StreamController<T> controller, T value) {
    if (_disposed || controller.isClosed) return;
    controller.add(value);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _subs) {
      await sub.cancel();
    }
    _subs.clear();
    await _player?.dispose();
    _player = null;
    await Future.wait([
      _position.close(),
      _duration.close(),
      _playing.close(),
      _buffering.close(),
      _completed.close(),
      _errors.close(),
    ]);
  }
}

/// Convenience factory so hosts can write:
/// ```dart
/// final engine = createMediaKitEngine();
/// ```
/// instead of importing media_kit's configuration types themselves.
PlaybackEngine createMediaKitEngine({String? libmpv}) {
  return MediaKitEngine(
    libmpv: libmpv,
    // `vo: 'null'` skips video output entirely — right for an audio-first
    // engine, and marginally cheaper to start.
    configuration: mk.PlayerConfiguration(title: 'm3e_player', vo: 'null'),
    capabilities: const EngineCapabilities(
      canSeek: true,
      canSetRate: true,
      canSetVolume: true,
      canSetPitch: true,
      canShuffle: true,
      canRepeat: true,
    ),
  );
}
