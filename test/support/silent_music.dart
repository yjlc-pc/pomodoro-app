import 'package:m3e_player/m3e_player.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';

/// A [MusicController] wired to the no-op engine.
///
/// Widget tests never have a sound device (and `libmpv` is not loaded in the
/// test VM), so every screen that can show the music button needs a controller
/// that simply does nothing. `init` is deliberately not called: without it the
/// library is empty, which is the state a fresh install is in.
MusicController silentMusicController() =>
    MusicController(player: PlayerController(NoopPlaybackEngine()));
