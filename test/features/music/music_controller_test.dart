import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/features/music/domain/music_library.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late Directory root;

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    root = Directory.systemTemp.createTempSync('music_ctrl_test');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// A file big enough to survive the size filter without being real audio.
  void song(String folder, String name) {
    File(p.join(root.path, folder, name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List<int>.filled(kMinimumTrackBytes + 1, 0));
  }

  Future<MusicController> controller() async {
    final music = MusicController(
      player: PlayerController(NoopPlaybackEngine()),
    );
    addTearDown(music.dispose);
    await music.init(await SharedPreferences.getInstance());
    return music;
  }

  String folder(String name) => p.join(root.path, name);

  test(
    'a folder becomes the playlist, and switching replaces the queue',
    () async {
      song('one', 'a.mp3');
      song('two', 'b.mp3');
      song('two', 'c.mp3');
      final music = await controller();

      await music.addFolder(folder('one'));
      expect(music.activeFolder, folder('one'));
      expect(music.tracks, hasLength(1));
      expect(music.player.queue, hasLength(1));
      expect(music.error, isNull);

      await music.addFolder(folder('two'));
      expect(music.activeFolder, folder('two'));
      expect(music.player.queue, hasLength(2));
    },
  );

  test(
    'removing a folder falls back to a remaining one, or empties the queue',
    () async {
      song('one', 'a.mp3');
      song('two', 'b.mp3');
      final music = await controller();
      await music.addFolder(folder('one'));
      await music.addFolder(folder('two'));

      await music.removeFolder(folder('two'));
      expect(music.folders, [folder('one')]);
      expect(music.activeFolder, folder('one'));
      expect(music.tracks, hasLength(1));

      await music.removeFolder(folder('one'));
      expect(music.folders, isEmpty);
      expect(music.activeFolder, isNull);
      expect(music.player.queue, isEmpty);
    },
  );

  test('folders, active playlist and volume survive a restart', () async {
    song('one', 'a.mp3');
    final first = await controller();
    await first.addFolder(folder('one'));
    await first.setVolume(0.25);

    final second = await controller();
    expect(second.folders, [folder('one')]);
    expect(second.activeFolder, folder('one'));
    expect(second.volume, 0.25);
    // Restoring the library must not start the music on its own.
    expect(second.player.isPlaying, isFalse);
  });

  test(
    'a folder deleted behind the app\'s back restores with no tracks',
    () async {
      song('one', 'a.mp3');
      final first = await controller();
      await first.addFolder(folder('one'));
      root.deleteSync(recursive: true);

      final second = await controller();
      expect(second.folders, [folder('one')]);
      expect(second.tracks, isEmpty);
    },
  );

  test('volume is clamped to 0..1', () async {
    final music = await controller();
    await music.setVolume(2.5);
    expect(music.volume, 1.0);
    await music.setVolume(-1);
    expect(music.volume, 0.0);
  });
}
