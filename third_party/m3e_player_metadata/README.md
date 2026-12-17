# m3e_player_metadata

Optional tag and embedded-cover reading for [`m3e_player`](../m3e_player).

The player core has **no parsing dependencies** on purpose — a host that already
has a library index (a database, a server) should never pay for reading ID3
frames off disk. Add this package only when you want to turn raw files into
`MediaItem`s.

```yaml
dependencies:
  m3e_player: ^0.1.0
  m3e_player_metadata: ^0.1.0
```

## The problem it solves

An `M3EArtwork` needs *somewhere* to get a picture. Without a tag reader the only
sources are a sibling `cover.jpg` or a generated gradient tile. Most real music
files carry the cover **inside** the file — 207 of the 219 audio files in the
author's library do — so without this package the UI falls back to gradients on
files that actually have beautiful art.

## Usage

```dart
import 'package:m3e_player_metadata/m3e_player_metadata.dart';

const reader = MediaMetadataReader(
  // Embedded covers are often 3000x3000. Cap what you hold in memory.
  maxArtBytes: 1536 * 1024,
);

final items = reader
    .readAll(files)                 // List<MediaItem>, unreadable files skipped
    .map((i) => i.title == null ? i.copyWith(title: prettyName(i.uri)) : i)
    .toList();

controller.setQueue(items);
```

`read` returns `null` when the file is not an audio container, and a
**uri-only** `MediaItem` when the tags are malformed but the audio may still
play — a corrupt ID3 frame should not make a playable file disappear from the
library.

### Returned uri

`MediaItem.uri` is the file's absolute `file:` URI
(`file:///home/me/音乐/王菲 - 世界赠予我的.flac`), ready to hand to an engine.

This matters: `File('relative.mp3').uri` yields a **scheme-less relative URI**,
which no engine can open, so the reader resolves against the current directory
first.

### Artwork bytes vs a location

Embedded art becomes `MediaItem.artBytes`; a cover file next to the audio is a
`MediaItem.artUri` path. If you set both, **bytes win** — they came from inside
the file and cannot go stale. `m3e_player` decodes either at layout size, so a
3000x3000 cover does not cost 36 MB of pixels for a 96-pixel thumbnail.

## Options

| Option | Default | Meaning |
| --- | --- | --- |
| `readArt` | `true` | Pull embedded pictures. Turn off to index a large library fast. |
| `maxArtBytes` | 2 MiB | Covers larger than this are **dropped**, not truncated. |
| `preferFrontCover` | `true` | Prefer the `coverFront` picture over whichever comes first. |

Tag values are cleaned before use: NUL bytes from fixed-width fields are
stripped, and whitespace-only values become `null` so the file-name fallback
takes over.

## Cost

Measured on 30 real files from a local library:

| `readArt` | Per file |
| --- | --- |
| `false` | ~2.4 ms |
| `true` | ~1.5 ms |

Parsing is **not** the bottleneck; the bytes you keep are. A 40-track queue with
covers averages ~8 MB of image bytes.

## Known limits

- Tag parsing is **synchronous file I/O**. `readAll` is sequential; chunk it
  yourself for very large libraries.
- `maxArtBytes` bounds memory held, not memory used *during decode* — that is
  why `m3e_player` also caps decode width.
- No network/stream tag reading; local files only.

## Tests

Fixtures in `test/fixtures/` are generated with ffmpeg (a tagged mp3 with a PNG
cover, a tagged flac, an untagged mp3, and a bare 8x8 PNG):

```sh
flutter test
```
