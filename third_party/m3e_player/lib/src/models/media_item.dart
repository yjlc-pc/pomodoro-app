import 'package:flutter/foundation.dart';

/// A single playable item.
///
/// [uri] is intentionally engine-agnostic: a local file path, an `http(s)` URL,
/// or any scheme the host's [PlaybackEngine] understands. The player never
/// parses it.
@immutable
class MediaItem {
  const MediaItem({
    required this.uri,
    this.id,
    this.title,
    this.artist,
    this.album,
    this.artUri,
    this.artBytes,
    this.duration,
    this.isLive = false,
    this.extras = const {},
  });

  /// Playable location — path or URL.
  final String uri;

  /// Stable identity used for "now playing" comparisons. Defaults to [uri].
  final String? id;

  /// Display title. Falls back to the file name when [title] is null.
  final String? title;

  /// Performer / author.
  final String? artist;

  /// Album or collection name.
  final String? album;

  /// Artwork location — an `http(s)` URL, a local path, or a `file:` URI.
  ///
  /// Ignored when [artBytes] is also set; bytes win because they came from
  /// inside the file and cannot go stale.
  final String? artUri;

  /// Artwork as encoded image bytes (PNG/JPEG/WebP), for covers that live in
  /// memory rather than at a location — most commonly ID3/FLAC embedded art
  /// extracted by the host or by `package:m3e_player_metadata`.
  ///
  /// Takes precedence over [artUri]. Kept as raw bytes rather than a decoded
  /// image so a queue of thousands of tracks costs nothing until art is
  /// actually shown.
  final Uint8List? artBytes;

  /// Known duration, when the host already has it (avoids a probe round-trip).
  final Duration? duration;

  /// Live streams report no meaningful duration and disable seeking.
  final bool isLive;

  /// Engine-specific payload passed through untouched.
  final Map<String, Object?> extras;

  /// Identity used for equality of "the same track".
  String get key => id ?? uri;

  /// Best-effort display title derived from the URI when none is supplied.
  String get displayTitle {
    final t = title;
    if (t != null && t.isNotEmpty) return t;
    // Strip the query/fragment first so `track.mp3?token=…` still reads well.
    var raw = uri.split('?').first.split('#').first;
    raw = raw.split('/').last;
    var decoded = Uri.decodeComponent(raw);
    if (decoded.isEmpty) return uri;
    // Drop a known media extension: "Yellow Submarine.mp3" -> "Yellow Submarine".
    final dot = decoded.lastIndexOf('.');
    if (dot > 0) {
      final ext = decoded.substring(dot + 1).toLowerCase();
      if (_strippableExtensions.contains(ext)) {
        decoded = decoded.substring(0, dot);
      }
    }
    return decoded;
  }

  /// Extensions considered noise in a title. Deliberately a whitelist: a
  /// trailing dot in a real title ("Sgt. Pepper") must survive.
  static const Set<String> _strippableExtensions = {
    'mp3',
    'm4a',
    'aac',
    'flac',
    'ogg',
    'oga',
    'opus',
    'wav',
    'wma',
    'aiff',
    'alac',
    'mp4',
    'm4v',
    'mkv',
    'webm',
    'mov',
    'avi',
    'ts',
    'm3u8',
    'mpd',
  };

  MediaItem copyWith({
    String? uri,
    String? id,
    String? title,
    String? artist,
    String? album,
    String? artUri,
    Uint8List? artBytes,
    Duration? duration,
    bool? isLive,
    Map<String, Object?>? extras,
  }) {
    return MediaItem(
      uri: uri ?? this.uri,
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      artUri: artUri ?? this.artUri,
      artBytes: artBytes ?? this.artBytes,
      duration: duration ?? this.duration,
      isLive: isLive ?? this.isLive,
      extras: extras ?? this.extras,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is MediaItem && other.key == key);

  @override
  int get hashCode => key.hashCode;

  @override
  String toString() => 'MediaItem($key)';
}
