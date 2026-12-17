import 'dart:io';
import 'dart:isolate';

import 'package:m3e_player/m3e_player.dart';
import 'package:m3e_player_metadata/m3e_player_metadata.dart';
import 'package:path/path.dart' as p;

/// Extensions the scanner will hand to the player.
///
/// Deliberately broader than "audio": players keep video files in the same
/// folder layout, mpv plays them fine, and the sheet only ever shows a title.
const Set<String> kMusicExtensions = <String>{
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
};

/// Folders that never hold user music, only build or tooling output.
const Set<String> kIgnoredDirectoryNames = <String>{
  'node_modules',
  '.git',
  '__pycache__',
  '.pytest_cache',
  'build',
  '.dart_tool',
};

/// Files below this size are almost always SFX, ringtones or half-downloaded
/// stubs rather than songs, and they would only clutter the queue.
const int kMinimumTrackBytes = 200 * 1024;

/// Key used in [MediaItem.extras] to remember which folder a track came from.
const String kFolderExtraKey = 'folder';

/// Human label for a folder path: its own basename, not the whole path.
String musicFolderName(String path) => p.basename(path);

/// Scans [path] for playable tracks, newest metadata included.
///
/// Runs on a background isolate: tag parsing is synchronous file I/O and a
/// hundred songs are enough to drop frames otherwise. The returned items carry
/// the folder in [MediaItem.extras] so a queue can be rebuilt without rescanning.
Future<List<MediaItem>> scanMusicFolder(String path) {
  return Isolate.run(() => _scanSync(path));
}

List<MediaItem> _scanSync(String path) {
  final directory = Directory(path);
  if (!directory.existsSync()) return const <MediaItem>[];

  final files = <File>[];
  try {
    for (final entity in directory.listSync(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final parentName = p.basename(entity.parent.path);
      if (kIgnoredDirectoryNames.contains(parentName)) continue;
      if (!kMusicExtensions.contains(_extensionOf(entity.path))) continue;
      try {
        if (entity.lengthSync() < kMinimumTrackBytes) continue;
      } on FileSystemException {
        continue;
      }
      files.add(entity);
    }
  } on FileSystemException {
    // A folder that vanished mid-scan still yields whatever was found.
  }

  files.sort((a, b) => a.path.compareTo(b.path));

  // Art is capped well below the reader's default: a 1536 KB cover already
  // decodes to ~9 MB of pixels, and the sheet draws it at 96dp.
  const reader = MediaMetadataReader(maxArtBytes: 1536 * 1024);
  final items = <MediaItem>[];
  for (final file in files) {
    MediaItem? item;
    try {
      item = reader.read(file);
    } catch (_) {
      // Unreadable tags must not hide a playable file.
      item = null;
    }
    item ??= MediaItem(uri: file.absolute.uri.toString());
    items.add(
      item.copyWith(
        title: item.title ?? _titleFromPath(file.path),
        extras: <String, Object?>{...item.extras, kFolderExtraKey: path},
      ),
    );
  }
  return items;
}

String _extensionOf(String path) {
  final dot = path.lastIndexOf('.');
  if (dot < 0) return '';
  return path.substring(dot + 1).toLowerCase();
}

/// Filename turned into a readable title when the tags are missing:
/// `01 - Song (Live).mp3` becomes `Song (Live)`.
String _titleFromPath(String path) => p
    .basenameWithoutExtension(path)
    .replaceFirst(RegExp(r'^\s*\d{1,3}\s*[-._)]\s*'), '');
