import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../music/domain/music_controller.dart';
import '../../music/domain/music_library.dart';
import '../../music/platform/android_native.dart';

/// Library management for the focus-time music player.
///
/// A folder *is* a playlist: each root the user adds shows up as one selectable
/// entry, and the selected one becomes the queue. This is the only place
/// folders can be added, which is why the player's empty state links here.
class MusicSettings extends StatelessWidget {
  const MusicSettings({super.key, this.compact = false});

  final bool compact;

  Future<void> _addFolder(BuildContext context) async {
    final music = context.read<MusicController>();
    // Android has no usable filesystem path for the picker: the native side
    // opens SAF and copies the chosen audio into app-private storage, handing
    // back a local folder the existing scanner can read.
    final directory = AndroidNative.isAndroid
        ? await AndroidNative.pickMusicFolder()
        : await getDirectoryPath(confirmButtonText: '选择');
    if (directory == null) return;
    try {
      await music.addFolder(directory);
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('添加失败: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final music = context.watch<MusicController>();
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final folders = music.folders;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (folders.isEmpty)
          ListTile(
            dense: compact,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 4)
                : null,
            leading: const Icon(Icons.library_music_outlined),
            title: const Text('还没有音乐文件夹'),
            subtitle: compact ? null : const Text('添加一个文件夹，它就是一个歌单'),
            trailing: IconButton(
              tooltip: '添加文件夹',
              icon: const Icon(Icons.add),
              onPressed: () => _addFolder(context),
            ),
          )
        else ...[
          // A single-choice list rather than chips: paths are long and the
          // selected one has to stay readable.
          for (final folder in folders)
            RadioListTile<String>(
              dense: compact,
              contentPadding: compact
                  ? const EdgeInsets.symmetric(horizontal: 4)
                  : null,
              value: folder,
              groupValue: music.activeFolder,
              onChanged: music.scanning
                  ? null
                  : (value) {
                      if (value != null) music.selectFolder(value);
                    },
              title: Text(
                musicFolderName(folder),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: compact
                  ? null
                  : Text(
                      AndroidNative.isAndroid ? '已导入到应用' : folder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
              secondary: IconButton(
                tooltip: '移除',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => music.removeFolder(folder),
              ),
            ),
          ListTile(
            dense: compact,
            contentPadding: compact
                ? const EdgeInsets.symmetric(horizontal: 4)
                : null,
            leading: music.scanning
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add),
            title: Text(music.scanning ? '正在扫描…' : '添加文件夹'),
            onTap: music.scanning ? null : () => _addFolder(context),
          ),
        ],
        if (music.error != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              music.error!,
              style: text.bodySmall?.copyWith(color: scheme.error),
            ),
          ),
      ],
    );
  }
}
