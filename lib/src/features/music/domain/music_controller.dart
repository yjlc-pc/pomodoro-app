import 'package:flutter/foundation.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:m3e_player_media_kit/m3e_player_media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'music_library.dart';

/// Owns the music library and the single [PlayerController] the app plays
/// through.
///
/// This replaces the old built-in ambient tracks: there is no shipped audio
/// any more, only the folders the user points at. A folder *is* a playlist —
/// pick one and its tracks become the queue, in filename order.
///
/// Persistence is written through on every mutation (folders, chosen playlist,
/// volume), so a restart comes back to the same place. Every engine failure is
/// caught and surfaced through [error] or the controller's own
/// [PlayerPhase.error] instead of taking the app down.
class MusicController extends ChangeNotifier {
  MusicController({PlayerController? player})
    : player = player ?? PlayerController(createMediaKitEngine()) {
    this.player.addListener(_onPlayerChanged);
  }

  static const _kFolders = 'music_folders';
  static const _kActiveFolder = 'music_active_folder';
  static const _kVolume = 'music_volume';

  /// The shared playback controller. Audio playback itself lives here; this
  /// class only decides *what* is queued.
  final PlayerController player;

  SharedPreferences? _prefs;
  final List<String> _folders = <String>[];
  String? _activeFolder;
  List<MediaItem> _tracks = const <MediaItem>[];
  bool _scanning = false;
  bool _initialized = false;
  String? _error;
  double _volume = 0.7;

  /// Folders the user added, in the order they were added.
  List<String> get folders => List<String>.unmodifiable(_folders);

  /// Folder currently feeding the queue, or null when none is available.
  String? get activeFolder => _activeFolder;

  /// Tracks of [activeFolder], in play order.
  List<MediaItem> get tracks => _tracks;

  /// True while a folder is being scanned.
  bool get scanning => _scanning;

  /// Whether there is anything to play at all.
  bool get hasTracks => _tracks.isNotEmpty;

  /// False when nothing is loaded yet, or the library is empty.
  bool get ready => _initialized && !_scanning;

  /// Last non-fatal library error, cleared on the next successful scan.
  String? get error => _error;

  double get volume => _volume;

  /// Restores the persisted library and starts playing it if possible.
  ///
  /// Must be called once at startup, before the UI reads [tracks].
  Future<void> init(SharedPreferences prefs) async {
    _prefs = prefs;
    _folders
      ..clear()
      ..addAll(prefs.getStringList(_kFolders) ?? const <String>[]);
    _activeFolder = prefs.getString(_kActiveFolder);
    _volume = (prefs.getDouble(_kVolume) ?? _volume).clamp(0.0, 1.0);

    try {
      await player.initialize();
      // Mute while restoring: the player's autoPlay is on, and its queue call
      // starts the engine before we get a chance to pause it. Loading at volume
      // zero makes the restore silent instead of a one-frame blip of music.
      await player.setVolume(0);
      _initialized = true;
      _error = null;
    } catch (e) {
      _error = '播放引擎不可用: $e';
    }

    // A folder removed outside the app (unplugged drive, deleted directory)
    // keeps its playlist name but would scan to nothing; drop it lazily rather
    // than failing the whole restore.
    final active = _activeFolder;
    if (active != null && _folders.contains(active)) {
      await _loadFolder(active, autoplay: false);
    } else {
      _activeFolder = null;
    }
    try {
      await player.setVolume(_volume);
    } catch (e) {
      _error ??= '音量设置失败: $e';
    }
    notifyListeners();
  }

  /// Adds [path] to the library and, unless another playlist is active, makes
  /// it the current one.
  Future<void> addFolder(String path, {bool activate = true}) async {
    if (!_folders.contains(path)) {
      _folders.add(path);
      await _persistFolders();
    }
    if (activate || _activeFolder == null) {
      await selectFolder(path);
    } else {
      notifyListeners();
    }
  }

  /// Removes [path] from the library. The active playlist falls back to the
  /// next remaining folder, or to nothing.
  Future<void> removeFolder(String path) async {
    _folders.remove(path);
    await _persistFolders();
    if (_activeFolder != path) {
      notifyListeners();
      return;
    }
    if (_folders.isEmpty) {
      _activeFolder = null;
      _tracks = const <MediaItem>[];
      await player.clearQueue();
      await _persistActiveFolder();
      notifyListeners();
      return;
    }
    await selectFolder(_folders.first);
  }

  /// Makes [path] the current playlist: rescans it and queues it.
  ///
  /// [autoplay] is false during restore so a restart does not start music on
  /// its own; picking a playlist by hand does start it.
  Future<void> selectFolder(String path, {bool autoplay = true}) async {
    await _loadFolder(path, autoplay: autoplay);
    await _persistActiveFolder();
    notifyListeners();
  }

  /// Rescans the active playlist, keeping the order stable.
  Future<void> rescan() async {
    final active = _activeFolder;
    if (active == null) return;
    await selectFolder(active, autoplay: false);
  }

  Future<void> _loadFolder(String path, {required bool autoplay}) async {
    _scanning = true;
    _error = null;
    notifyListeners();
    try {
      final items = await scanMusicFolder(path);
      _tracks = items;
      _activeFolder = path;
      if (items.isEmpty) {
        await player.clearQueue();
      } else {
        // The controller's autoPlay flag decides this; it is true so that
        // picking a playlist starts playing. Restoring pauses explicitly.
        await player.setQueue(items, startIndex: 0);
        if (!autoplay) await player.pause();
      }
    } catch (e) {
      _tracks = const <MediaItem>[];
      _error = '扫描失败: $e';
    } finally {
      _scanning = false;
      notifyListeners();
    }
  }

  /// Sets playback volume, clamped to 0..1 and persisted.
  Future<void> setVolume(double value) async {
    final clamped = value.clamp(0.0, 1.0);
    _volume = clamped;
    try {
      await player.setVolume(clamped);
    } catch (e) {
      _error = '音量设置失败: $e';
    }
    final prefs = _prefs;
    if (prefs != null) {
      try {
        await prefs.setDouble(_kVolume, clamped);
      } catch (_) {
        // Best effort: playback keeps working without it.
      }
    }
    notifyListeners();
  }

  Future<void> _persistFolders() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      await prefs.setStringList(_kFolders, _folders);
    } catch (_) {
      // Best effort.
    }
  }

  Future<void> _persistActiveFolder() async {
    final prefs = _prefs;
    if (prefs == null) return;
    try {
      final active = _activeFolder;
      if (active == null) {
        await prefs.remove(_kActiveFolder);
      } else {
        await prefs.setString(_kActiveFolder, active);
      }
    } catch (_) {
      // Best effort.
    }
  }

  void _onPlayerChanged() => notifyListeners();

  @override
  void dispose() {
    player.removeListener(_onPlayerChanged);
    player.dispose();
    super.dispose();
  }
}
