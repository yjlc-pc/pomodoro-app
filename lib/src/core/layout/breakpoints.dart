/// Window-class boundaries shared by every screen and widget.
///
/// These used to live in `screens/main_shell.dart` next to the navigation code
/// that happens to consult them, which forced widgets to import a screen for a
/// single constant — the wrong dependency direction, and it made the two look
/// coupled when they are not.
library;

/// Compact/Medium boundary: below this a screen uses compact margins and a
/// single pane; at or above it switches to medium margins and, where
/// applicable, a second pane.
const double kCompactBreakpoint = 600;

/// Expanded boundary: at or above this the shell swaps the bottom
/// [NavigationBar] for a labelled [NavigationRail].
const double kExpandedBreakpoint = 840;

/// Wrist boundary: below this the viewport is a smartwatch face.
///
/// A 320px panel at dpr 2 is 160dp wide, and the normal shell spends 56dp on
/// the app bar plus 80dp on the navigation bar — 136 of 160dp on chrome, which
/// leaves nothing for content. Screens below this switch to the wrist layout:
/// a 36dp icon rail, no app bar, and a compact type scale.
const double kWristBreakpoint = 220;

/// Build-level compact mode for the watch APK.
///
/// Build with:
///
///   flutter build apk --release --target-platform android-arm \
///     --dart-define=COMPACT=true
///
/// This is a compile-time constant, so a normal build keeps the responsive
/// desktop/phone layouts and a COMPACT build always takes the wrist path.
const bool kCompactMode = bool.fromEnvironment('COMPACT');

/// Whether [width] should use the wrist/compact layout.
///
/// A COMPACT build returns true at every width: the watch APK should never
/// fall back to the 56dp app bar + 80dp navigation bar shell, even if the
/// window manager reports a larger logical size.
bool useWristLayout(double width) => kCompactMode || width < kWristBreakpoint;
