import 'package:flutter/material.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:provider/provider.dart';

import '../domain/music_controller.dart';
import '../domain/music_library.dart';

/// The app bar entry point to music.
///
/// Replaces the old ambient "white noise" pill: instead of a chip that opened a
/// built-in track picker, this is a single icon that opens the M3 player sheet
/// for the user's own library. It only shows during focus — that is the phase
/// that used to offer background sound — and it stays tappable when there is no
/// music yet, so the empty state can point at the settings screen.
class MusicButton extends StatelessWidget {
  const MusicButton({super.key, required this.onOpenSettings});

  /// Opens the settings screen; used by the empty-library state.
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicController>();
    final scheme = Theme.of(context).colorScheme;
    final playing = music.player.isPlaying;
    final visible = music.hasTracks;

    return IconButton(
      tooltip: visible ? '音乐' : '添加音乐',
      // The equalizer glyph doubles as a "now playing" hint without adding a
      // second, wider widget to a toolbar that already holds the settings gear.
      icon: Icon(
        visible
            ? (playing ? Icons.graphic_eq : Icons.music_note_outlined)
            : Icons.music_note_outlined,
      ),
      onPressed: () => _openSheet(context, music),
      color: playing ? scheme.primary : null,
    );
  }

  Future<void> _openSheet(BuildContext context, MusicController music) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
      builder: (sheetContext) {
        if (!music.hasTracks) {
          return _EmptyLibrarySheet(
            scanning: music.scanning,
            error: music.error,
            folderName: music.activeFolder == null
                ? null
                : musicFolderName(music.activeFolder!),
            onOpenSettings: () {
              Navigator.of(sheetContext).pop();
              onOpenSettings();
            },
          );
        }
        return M3EPlayerSheet(
          controller: music.player,
          footer: _MusicFooter(music: music),
        );
      },
    );
  }
}

/// The sheet shown when there is nothing to play.
///
/// Its only job is to explain the model — a folder *is* a playlist — and send
/// the user to the place where folders are added.
class _EmptyLibrarySheet extends StatelessWidget {
  const _EmptyLibrarySheet({
    required this.scanning,
    required this.error,
    required this.folderName,
    required this.onOpenSettings,
  });

  final bool scanning;
  final String? error;
  final String? folderName;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Icon(
                    Icons.library_music_outlined,
                    size: 36,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        scanning ? '正在扫描音乐…' : '还没有音乐',
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        folderName == null
                            ? '在设置里添加一个音乐文件夹，它就是一个歌单。'
                            : '「$folderName」里没有找到可播放的歌曲。',
                        style: text.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (error != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: scheme.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      error!,
                      style: text.bodySmall?.copyWith(color: scheme.error),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onOpenSettings,
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text('去设置添加'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Playlist name and volume, pinned under the transport row.
///
/// The sheet's own controls cover the queue; these two are the parts the
/// pomodoro app adds, because volume and "which folder" are its settings, not
/// the player's.
class _MusicFooter extends StatelessWidget {
  const _MusicFooter({required this.music});

  final MusicController music;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final active = music.activeFolder;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Icon(
              Icons.queue_music_rounded,
              size: 16,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                active == null ? '未选择歌单' : musicFolderName(active),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
            Text(
              '${music.tracks.length} 首',
              style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        Row(
          children: [
            Icon(
              music.volume == 0
                  ? Icons.volume_off_rounded
                  : (music.volume < 0.5
                        ? Icons.volume_down_rounded
                        : Icons.volume_up_rounded),
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
            Expanded(
              child: Slider(value: music.volume, onChanged: music.setVolume),
            ),
          ],
        ),
      ],
    );
  }
}
