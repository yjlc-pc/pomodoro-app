/// Material 3 Expressive media player — embeddable widgets and a headless
/// controller.
///
/// Two ways in:
///
/// **Drop-in (simplest)** — wrap your app subtree once, then mount the widgets
/// anywhere below it. They pick up the ambient controller through the scope.
///
/// ```dart
/// M3EPlayerHost(
///   engine: MediaKitEngine(),          // from m3e_player_media_kit
///   builder: (context) => MaterialApp(
///     theme: buildM3EExpressiveTheme(),
///     home: Scaffold(
///       body: const M3EPlayerPage(),
///       bottomNavigationBar: const M3EMiniPlayer(),
///     ),
///   ),
/// );
/// ```
///
/// **Explicit** — keep your own controller and pass it to each widget. Useful
/// when playback lives in a service and the UI is one consumer among many.
///
/// ```dart
/// final controller = PlayerController(engine);
/// await controller.initialize();
/// await controller.open(MediaItem(uri: 'https://example.com/a.mp3'));
///
/// M3EPlayerPage(controller: controller);
/// ```
library;

export 'src/controller/player_controller.dart';
export 'src/engine/playback_engine.dart';
export 'src/foundation/m3e_shapes.dart';
export 'src/foundation/m3e_springs.dart';
export 'src/models/engine_capabilities.dart';
export 'src/models/media_item.dart';
export 'src/theme/m3e_player_theme.dart';
export 'src/widgets/artwork.dart';
export 'src/widgets/controls.dart';
export 'src/widgets/m3e_player_scope.dart';
export 'src/widgets/mini_player.dart';
export 'src/widgets/player_page.dart';
export 'src/widgets/player_sheet.dart';
export 'src/widgets/seek_bar.dart';
