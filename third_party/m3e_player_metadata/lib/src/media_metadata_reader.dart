import 'dart:io';
import 'dart:typed_data';

import 'package:audio_metadata_reader/audio_metadata_reader.dart' as amr;
import 'package:m3e_player/m3e_player.dart';

/// Reads tags and embedded cover art out of audio files.
///
/// Kept out of `package:m3e_player` on purpose: the player itself stays free of
/// parsing dependencies, and a host that already has its own library index never
/// pays for this.
///
/// Typical use is to enrich a queue once, at scan time:
///
/// ```dart
/// final reader = MediaMetadataReader(maxArtBytes: 512 * 1024);
/// final items = await Future.wait(
///   files.map((f) async => reader.read(f) ?? MediaItem(uri: f.uri.toString())),
/// );
/// ```
class MediaMetadataReader {
  const MediaMetadataReader({
    this.readArt = true,
    this.maxArtBytes = 2 * 1024 * 1024,
    this.preferFrontCover = true,
  });

  /// Whether to pull embedded pictures. Disable to index a large library fast —
  /// tags alone cost a few milliseconds per file, art can be thousands of times
  /// more.
  final bool readArt;

  /// Covers larger than this are dropped rather than held in memory.
  ///
  /// Embedded art runs large: a 3000x3000 JPEG is ~7 MB on disk, and decoding
  /// it costs ~36 MB of pixels. The player only ever draws it into a few hundred
  /// logical pixels, so oversized art is waste. Skipping it is better than
  /// blowing up the heap on a 500-track queue; the generated tile covers the gap.
  final int maxArtBytes;

  /// When several pictures are present, prefer the "front cover" one over
  /// whatever happens to be first.
  final bool preferFrontCover;

  /// Reads [file] and returns a [MediaItem], or `null` when the file has no
  /// readable tags.
  ///
  /// The returned item's [MediaItem.uri] is the file's `file:` URI, so it can be
  /// handed straight to an engine.
  MediaItem? read(File file) {
    final amr.AudioMetadata meta;
    try {
      meta = amr.readMetadata(file, getImage: readArt);
    } on amr.NoMetadataParserException {
      // Not an audio container we understand — still playable, just untagged.
      return null;
    } on amr.MetadataParserException {
      // Malformed tags: the audio may be fine, so keep the item, drop the tags.
      return MediaItem(uri: _uriFor(file));
    } on FileSystemException {
      return null;
    }

    return MediaItem(
      uri: _uriFor(file),
      title: _clean(meta.title),
      artist: _clean(meta.artist),
      album: _clean(meta.album),
      duration: meta.duration,
      artBytes: readArt ? _pickArt(meta.pictures) : null,
    );
  }

  /// Reads [files], keeping only those that produced an item.
  ///
  /// Sequential on purpose: tag parsing is sync file I/O, and running it in a
  /// background isolate requires the whole library list to be sendable. Hosts
  /// with hundreds of thousands of files should chunk this themselves.
  List<MediaItem> readAll(Iterable<File> files) => [
    for (final file in files)
      if (read(file) case final item?) item,
  ];

  Uint8List? _pickArt(List<amr.Picture> pictures) {
    if (pictures.isEmpty) return null;

    var chosen = pictures.first;
    if (preferFrontCover) {
      for (final picture in pictures) {
        if (picture.pictureType == amr.PictureType.coverFront) {
          chosen = picture;
          break;
        }
      }
    }
    if (chosen.bytes.length > maxArtBytes) return null;
    return chosen.bytes;
  }

  /// Absolute `file:` URI for [file].
  ///
  /// `File('relative.mp3').uri` yields a *relative* URI with no scheme, which is
  /// useless to an engine that expects a location. Resolve against the current
  /// directory first.
  static String _uriFor(File file) => file.absolute.uri.toString();

  /// Tag values routinely carry padding, NULs from fixed-width fields, or are
  /// whitespace-only. Treat those as absent so the file name fallback kicks in.
  static String? _clean(String? value) {
    if (value == null) return null;
    final trimmed = value.replaceAll('\u0000', '').trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}
