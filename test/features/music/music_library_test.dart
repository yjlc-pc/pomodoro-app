import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:pomodoro_app/src/features/music/domain/music_library.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('music_lib_test');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  /// A file just big enough to survive the size filter, without real audio.
  void song(String name, {int bytes = kMinimumTrackBytes + 1}) {
    File(p.join(root.path, name))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List<int>.filled(bytes, 0));
  }

  test(
    'keeps playable extensions, skips tiny files and tooling folders',
    () async {
      song('a.mp3');
      song('b.flac');
      song('c.ogg');
      song('d.txt');
      song('e.mp3', bytes: 1024); // a stub, not a song
      song(p.join('build', 'noise.mp3'));
      song(p.join('.git', 'blob.mp3'));

      final items = await scanMusicFolder(root.path);

      expect(items.map((i) => p.basename(i.uri)), ['a.mp3', 'b.flac', 'c.ogg']);
    },
  );

  test('falls back to the filename for the title and tags the folder', () async {
    song('07 - Morning Light.mp3');

    final items = await scanMusicFolder(root.path);

    // A zero-filled file has no readable tags: the title comes from the filename
    // with its leading track number stripped.
    expect(items.single.displayTitle, 'Morning Light');
    expect(items.single.extras[kFolderExtraKey], root.path);
  });

  test('a missing folder scans to nothing instead of throwing', () async {
    expect(await scanMusicFolder(p.join(root.path, 'nope')), isEmpty);
  });
}
