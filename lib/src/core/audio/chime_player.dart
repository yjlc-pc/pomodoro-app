import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

/// Plays the short phase-change chime and nothing else.
///
/// The chime used to live on the ambient-track player, which also owned the
/// looping white-noise clips. Those clips are gone — music is the user's own
/// library now, played by `m3e_player` — but the chime is a *notification*, so
/// it stays on SoLoud: it needs no file, plays instantly, and is completely
/// independent of what the music player is doing.
abstract interface class ChimeEngine {
  Future<void> init();

  /// Plays the chime. Implementations must not throw and should clean the
  /// synthesized source up on their own.
  Future<void> playChime();
  Future<void> dispose();
}

/// Real [ChimeEngine] backed by the flutter_soloud plugin.
class SoLoudChimeEngine implements ChimeEngine {
  final SoLoud _soloud = SoLoud.instance;

  @override
  Future<void> init() => _soloud.init();

  /// Synthesizes the chime instead of shipping an audio asset.
  ///
  /// A pure sine is the softest waveform SoLoud offers — unlike square or saw
  /// it carries no upper harmonics — so a short blip reads as a "ding" rather
  /// than a buzzer. The source is generated per call and disposed once it has
  /// rung out, so no waveform buffer outlives the sound.
  ///
  /// The gain envelope matters as much as the pitch: cutting a sine dead
  /// produces an audible click at the tail, so the volume is stepped down
  /// before the handle is stopped.
  @override
  Future<void> playChime() async {
    AudioSource? source;
    SoundHandle? handle;
    try {
      source = await _soloud.loadWaveform(WaveForm.sin, false, 1.0, 0);
      handle = _soloud.play(source, volume: _chimePeak);
      for (final gain in _chimeEnvelope) {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        _soloud.setVolume(handle, gain);
      }
      await Future<void>.delayed(const Duration(milliseconds: 60));
      await _soloud.stop(handle);
    } catch (_) {
      // A missing or busy audio device must not take the app down.
    } finally {
      final pending = source;
      if (pending != null) {
        try {
          await _soloud.disposeSource(pending);
        } catch (_) {
          // Best-effort cleanup.
        }
      }
    }
  }

  /// Peak gain of the chime. Deliberately modest — it is a notification, not a
  /// soundtrack.
  static const double _chimePeak = 0.45;

  /// Gain steps applied over the decay, reaching near-silence before stop.
  static const List<double> _chimeEnvelope = <double>[0.3, 0.16, 0.05];

  @override
  Future<void> dispose() async {
    _soloud.deinit();
  }
}

/// Owns the phase-change chime: one engine, one persisted "is it available"
/// flag, and a [playChime] that never throws.
class ChimePlayer extends ChangeNotifier {
  ChimePlayer({ChimeEngine? engine}) : _engine = engine ?? SoLoudChimeEngine();

  final ChimeEngine _engine;

  bool _available = false;
  String? _lastError;

  /// False when the audio engine failed to initialize (e.g. no audio device).
  bool get available => _available;

  /// Last non-fatal error message, cleared on the next successful play.
  String? get lastError => _lastError;

  /// Initializes the engine. Safe to call once at startup; on failure the
  /// chime stays disabled rather than throwing to the caller.
  Future<void> init() async {
    try {
      await _engine.init();
      _available = true;
      _lastError = null;
    } catch (e) {
      _available = false;
      _lastError = '提示音引擎不可用: $e';
    }
    notifyListeners();
  }

  /// Plays the chime. No-op when the engine is unavailable; never throws.
  Future<void> playChime() async {
    if (!_available) return;
    try {
      await _engine.playChime();
      _lastError = null;
    } catch (e) {
      _lastError = '提示音播放失败: $e';
      notifyListeners();
    }
  }

  @override
  Future<void> dispose() async {
    await _engine.dispose();
    super.dispose();
  }
}
