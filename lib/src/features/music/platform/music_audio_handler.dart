import 'package:audio_service/audio_service.dart';
import 'package:m3e_player/m3e_player.dart' as m3e;
import 'package:path/path.dart' as p;

import '../domain/music_controller.dart';

/// Bridges the in-app [PlayerController] to Android's media notification, lock
/// screen controls, headset buttons and audio focus via `audio_service`.
///
/// The player stays the single source of truth: [BaseAudioHandler] callbacks
/// (`play`, `pause`, `skipToNext`, ...) are forwarded to it, and every player
/// notification is mirrored back into [playbackState] / [mediaItem].
class MusicAudioHandler extends BaseAudioHandler {
  MusicAudioHandler(this.controller) : _player = controller.player {
    _player.addListener(_sync);
    _sync();
  }

  final MusicController controller;
  final m3e.PlayerController _player;

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> skipToNext() => _player.next();

  @override
  Future<void> skipToPrevious() => _player.previous();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> stop() async {
    await _player.pause();
    await super.stop();
  }

  void _sync() {
    final current = _player.current;
    if (current != null) {
      mediaItem.add(_toMediaItem(current));
    }
    if (_player.queue.isNotEmpty) {
      queue.add(_player.queue.map(_toMediaItem).toList(growable: false));
    } else {
      queue.add(const <MediaItem>[]);
    }

    final state = switch (_player.phase) {
      m3e.PlayerPhase.idle => AudioProcessingState.idle,
      m3e.PlayerPhase.loading => AudioProcessingState.loading,
      m3e.PlayerPhase.completed => AudioProcessingState.completed,
      m3e.PlayerPhase.error => AudioProcessingState.error,
      _ => AudioProcessingState.ready,
    };
    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          _player.isPlaying ? MediaControl.pause : MediaControl.play,
          MediaControl.skipToNext,
        ],
        systemActions: const {MediaAction.seek},
        androidCompactActionIndices: const [0, 1, 2],
        processingState: state,
        playing: _player.isPlaying,
        updatePosition: _player.position,
        speed: _player.rate,
        queueIndex: _player.index >= 0 ? _player.index : null,
      ),
    );
  }

  MediaItem _toMediaItem(m3e.MediaItem item) {
    final title = item.title?.trim();
    return MediaItem(
      id: item.id ?? item.uri,
      title: (title == null || title.isEmpty) ? p.basename(item.uri) : title,
      artist: item.artist,
      album: item.album,
      duration: item.duration,
      artUri: _artUri(item),
    );
  }

  Uri? _artUri(m3e.MediaItem item) {
    if (item.artBytes != null) return null;
    final raw = item.artUri;
    if (raw == null || raw.isEmpty) return null;
    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.hasScheme) return parsed;
    return Uri.file(raw);
  }

  void dispose() {
    _player.removeListener(_sync);
  }
}
