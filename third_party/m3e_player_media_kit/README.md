# m3e_player_media_kit

`media_kit` / `libmpv` adapter for [`m3e_player`](../m3e_player).

```yaml
dependencies:
  m3e_player:
    path: ../packages/m3e_player
  m3e_player_media_kit:
    path: ../packages/m3e_player_media_kit
```

```dart
import 'package:m3e_player/m3e_player.dart';
import 'package:m3e_player_media_kit/m3e_player_media_kit.dart';

final controller = PlayerController(createMediaKitEngine());
await controller.initialize();
await controller.open(MediaItem(uri: '/home/me/song.mp3'));
```

## What it deliberately does not depend on

Only `media_kit` — which is pure FFI and loads `libmpv` at runtime.

It does **not** depend on `media_kit_video` or `media_kit_libs_*`. Those pull in
native build steps; on Linux `media_kit_video` hard-requires the mpv development
headers (`pkg-config mpv`), which are not installable without root on many
desktops. Depending on them would make this adapter break hosts' builds for no
functional gain, since audio needs only the runtime `libmpv`.

If your machine *does* have the headers and you want video, add
`media_kit_video` yourself and pass a surface builder:

```dart
final engine = MediaKitEngine(
  videoSurfaceBuilder: (context, player) => Video(
    controller: VideoController(player),
    controls: NoVideoControls,
  ),
  capabilities: const EngineCapabilities(hasVideo: true),
);
```

The controller's `capabilities.hasVideo` stays `false` unless both the
capability flag and a surface builder are present, so the UI will not offer a
video area it cannot fill.

## API

```dart
MediaKitEngine({
  String? libmpv,                                    // explicit .so path
  Widget Function(BuildContext, mk.Player)? videoSurfaceBuilder,
  mk.PlayerConfiguration configuration,
  EngineCapabilities capabilities,
})

PlaybackEngine createMediaKitEngine({String? libmpv});
```

`libmpv` resolution when omitted: `LIBMPV_LIBRARY_PATH`, then `libmpv.so`,
`libmpv.so.2`, `libmpv.so.1`. `createMediaKitEngine()` uses `vo: 'null'`
because this adapter renders no video unless you supply a surface.

`MediaKitEngine.player` exposes the underlying `mk.Player` for anything this
interface does not cover (tracks, subtitles, audio devices).

## Locale handling

`libmpv` refuses to initialise under a non-C `LC_NUMERIC`, and the Flutter GTK
embedder does not normalise it. On a `zh_CN.UTF-8` desktop the symptom is
`mpv_create()` returning `NULL` and a segfault inside `mpv_set_option` — a
stack trace that points nowhere near locales.

`initialize()` calls `setlocale(LC_NUMERIC, "C")` via FFI on Linux before
`libmpv` loads, so hosts do not need to wrap their launch in `LC_ALL=C`. This is
the only reason the package depends on `ffi`.

## Integration test

Needs `libmpv` and a local audio file.

```sh
flutter test test/media_kit_integration_test.dart --tags integration
# or point it at a specific file:
M3E_TEST_MEDIA=/path/to/file.mp3 flutter test test/media_kit_integration_test.dart --tags integration
```

It asserts that position actually advances and that a seek lands on the
requested time, using a real decoder — not a mock.
