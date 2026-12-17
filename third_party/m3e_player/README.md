# m3e_player

Embeddable Material 3 Expressive media player — headless controller, three
player surfaces, and real spring motion. **Zero native dependencies.**

```yaml
dependencies:
  m3e_player:
    path: ../packages/m3e_player
```

## Install the engine separately

This package never touches a media backend. Pick one:

```dart
// Batteries included (media_kit / libmpv):
PlayerController(createMediaKitEngine());

// Or bring your own stack:
class MyEngine implements PlaybackEngine { /* … */ }
PlayerController(MyEngine());
```

`m3e_player_media_kit` is the shipped adapter. Anything that can open a URI,
report position, and emit completion can back this UI.

## The controller

`PlayerController` is a plain `ChangeNotifier` with no `BuildContext` and no UI
imports. It can live in a service, a router singleton, or a background isolate
boundary.

```dart
final controller = PlayerController(createMediaKitEngine(), autoPlay: true);
await controller.initialize();
await controller.setQueue(items, startIndex: 0);

controller.play();
await controller.seek(const Duration(seconds: 30));
controller.setRepeatMode(PlayerRepeatMode.all);
controller.cycleRepeatMode();     // off → all → one → off
```

Useful surface: `phase`, `queue`, `index`, `current`, `position`, `duration`,
`progress`, `remaining`, `isPlaying`, `isBuffering`, `volume`, `rate`,
`repeatMode`, `shuffleEnabled`, `hasNext`, `hasPrevious`, `error`,
`capabilities`. Mutators: `setQueue`, `addToQueue`, `playNext`, `open`,
`jumpTo`, `removeAt`, `clearQueue`, `next`, `previous`, `setVolume`, `setRate`,
`setRepeatMode`, `cycleRepeatMode`, `setShuffle`.

`dispose()` is idempotent and disposes the engine.

## The widgets

```dart
M3EMiniPlayer({controller, onTap, showProgress, showSkip, artworkBuilder, trailing, margin})
M3EPlayerPage({controller, artworkBuilder, actions, onClose, videoBuilder,
               showQueueButton, showVolume, padding})
M3EPlayerSheet({controller, artworkBuilder, showQueueAction, onExpand, footer})
showM3EPlayerSheet(context, {controller, isScrollControlled, onExpand})
showM3EQueueSheet(context, controller)
M3EQueueSheet({controller})
```

Every `controller:` is optional when a `M3EPlayerScope` is above in the tree.

**Every widget listens to the controller itself.** Passing a controller
explicitly works exactly like reading it from a scope — the title, elapsed
time, buffering state, volume and queue all update live. Do not rely on an
ambient `InheritedNotifier` for that; the standalone controls (`M3EPlayPauseButton`,
`M3ERepeatButton`, `M3EShuffleButton`, `M3EVolumeControl`, `M3ESeekBar`) subscribe
on their own too, so they also work when a host drops them into its own toolbar.
A nested `ListenableBuilder` inside a surface that already listens costs one
extra rebuild and is deliberate: the alternative is a control that silently
freezes depending on where it was mounted.

### Responsive layout

`M3EPlayerPage` picks between two layouts at a **720 pt** width breakpoint:

| Window | Layout |
| --- | --- |
| `< 720` | stacked — hero artwork above title, scrubber and transport |
| `>= 720` | side by side — hero on the left, controls as a column on the right, plus a volume slider (`showVolume` to hide it) |

The hero is capped at 420 pt and the whole block at 1080 pt, so a maximised
window does not stretch the transport across the desk.

### Keyboard

`M3EPlayerPage` autofocuses a node and binds the shortcuts below, so a desktop
user can drive playback without the pointer. Bindings live inside the page, so a
host that maps <kbd>space</kbd> to something else keeps its own handler while
this surface is closed.

| Key | Action |
| --- | --- |
| <kbd>space</kbd> / <kbd>media play pause</kbd> | toggle play/pause |
| <kbd>←</kbd> / <kbd>→</kbd> | seek ∓/± 10 s, clamped to the track |
| <kbd>media track previous</kbd> / <kbd>next</kbd> | previous / next item |

### Failure states

`PlayerController.phase` can reach `PlayerPhase.error` (a decode failure, a
missing codec, a dead URL). Every surface reports it rather than looking
merely paused:

| Surface | Treatment |
| --- | --- |
| `M3EPlayerPage` | inline `errorContainer` notice with the engine message and a **retry** button that re-opens the current item |
| `M3EPlayerSheet` | one-line `播放失败` with an error icon |
| `M3EMiniPlayer` | the subtitle switches from artist to `播放失败` in `colorScheme.error` |
| `M3ESeekBar` / transport | unchanged — position simply stops advancing |

### Sheet → page

`M3EPlayerSheet` is the half-expanded surface. Give it `onExpand` (or pass it to
`showM3EPlayerSheet`) and the artwork plus a chevron become the affordance that
lifts the user to `M3EPlayerPage`; the sheet closes itself first so the page is
not left with a sheet stacked underneath.

`M3EMiniPlayer` collapses to zero height when nothing is loaded — it does not
reserve a strip of dead space — and animates back open when a track appears.

## Artwork sources

`MediaItem` carries artwork in two forms, and either works everywhere:

| Field | Use for | Notes |
| --- | --- | --- |
| `artBytes` | embedded ID3/FLAC/MP4 art | **Wins** over `artUri` when both are set |
| `artUri` | `http(s)` URL, local path, or `file:` URI | `File(path).uri.toString()` is accepted |

`artBytes` is raw encoded bytes, not a decoded image — a queue of thousands costs
nothing until a tile is actually drawn.

Both are decoded at **layout size** via `LayoutBuilder` + `cacheWidth`. This
matters more than it looks: embedded covers are routinely 3000x3000, which is
~200 KB on disk but ~36 MB of pixels once decoded. Capping the decode makes a
queue of such covers cost kilobytes instead of gigabytes.

A missing or unloadable cover falls back to a deterministic gradient tile
derived from the item key, so the same track always gets the same tile.

To get tags and embedded art off disk, use
[`package:m3e_player_metadata`](../m3e_player_metadata) — deliberately separate
so the core has no parsing dependency.

`M3EPlayerPage.videoBuilder` is where a video surface goes. If your engine can
render frames, pass a builder and return your surface widget; the artwork
becomes the fallback. If it returns null, you get an audio-only page and no
empty black rectangle.

## Scope vs. explicit

```dart
// Scoped: mount widgets bare, anywhere below.
M3EPlayerHost(engine: createMediaKitEngine(), builder: (c) => MyApp());

// Explicit: pass the controller. Better when you own its lifetime.
M3EPlayerScope(controller: controller, child: myApp);
```

`M3EPlayerHost` creates and initializes a controller for you and disposes it
with the widget. `M3EPlayerScope` only publishes an existing one.

## Theme

Widgets read `Theme.of(context)` and nothing else, so they inherit your
`ColorScheme`. Override player-specific tokens with the extension:

```dart
MaterialApp(
  theme: ThemeData(
    extensions: const [
      M3EPlayerTheme(
        motionStyle: M3EMotionStyle.playful,
        showArtworkBlur: false,
      ),
    ],
  ),
)
```

`buildM3EExpressiveTheme()` is a convenience `ThemeData` factory that seeds an
expressive `ColorScheme`, adds `InkSparkle`, stadium-shaped buttons, and installs
the extension.

Nothing breaks if you supply no theme at all: every token falls back to a value
derived from the ambient `ColorScheme`, including under a bare `ThemeData()`.

## Expressive motion, without the SDK requirement

`M3ESprings` carries the published M3E spring specifications (mass 1.0,
stiffness and damping per the token set) for both `standard` and `expressive`,
plus `fromTokens()` for custom values.

```dart
M3ESprings.expressiveDefaultSpatial   // stiffness 380, ζ 0.8 — overshoots
M3ESprings.standardDefaultSpatial     // stiffness 700, ζ 0.9
M3ESprings.dampingRatioOf(spring)     // derive ζ from stiffness + damping
```

```dart
controller.animateWithSpring(M3ESprings.expressiveFastSpatial, target: 1.0);
```

`M3EShapes` covers the corner scale (`small` 8 → `extraExtraLarge` 36, `full`)
and `expressivePinch(r)`, the asymmetric corner treatment where one corner is
tighter than the others.

## Testing your integration

`PlaybackEngine` is a small interface, so a fake is a few lines. The package's
own suite uses exactly that approach; see `test/player_controller_test.dart` for
a reusable `FakeEngine`.

Two things to watch when you write widget tests against this package:

- An indeterminate progress indicator makes `pumpAndSettle` never terminate.
  For buffering states, use `pump()` + `pump(Duration(milliseconds: 300))`.
- Spring animations settle on their own schedule and are not monotonic across
  styles. Assert on overshoot and damping ratio rather than wall-clock settle
  time.

## Visual checks

`test/golden_test.dart` renders each surface at 3x inside the headless test
engine and compares against `test/goldens/`. Register `Roboto` and
`MaterialIcons` with a `FontLoader` in `setUpAll`, or every glyph renders as a
box. Pump ~40 frames by hand instead of calling `pumpAndSettle`, so the spring
settles deterministically.

```sh
flutter test test/golden_test.dart --update-goldens
```

