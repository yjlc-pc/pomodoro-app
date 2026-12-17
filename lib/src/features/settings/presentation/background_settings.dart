import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../domain/settings_controller.dart';

/// Wallpaper picker for the four app pages.
///
/// The image is painted behind the page bodies only — the navigation bar, rail
/// and window title bar keep their own container colours — and the theme's
/// `surface` role is made transparent while it is set, so cards and sheets stay
/// opaque on top of it. That is why the control here is just "picture" plus
/// "how strongly", with no per-element options.
class BackgroundSettings extends StatelessWidget {
  const BackgroundSettings({super.key, this.compact = false});

  final bool compact;

  /// Image formats the file picker offers. Everything Skia can decode is fair
  /// game; the list is the intersection of what users actually have and what
  /// `Image.file` handles without a plugin.
  static const XTypeGroup _imageTypes = XTypeGroup(
    label: '图片',
    extensions: <String>['png', 'jpg', 'jpeg', 'webp', 'bmp', 'gif'],
  );

  Future<void> _pick(BuildContext context) async {
    final controller = context.read<SettingsController>();
    final file = await openFile(acceptedTypeGroups: const [_imageTypes]);
    if (file == null) return;
    await controller.setBackgroundImage(file.path);
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<SettingsController>();
    final theme = Theme.of(context);
    final path = controller.backgroundImagePath;
    final name = path?.split(RegExp(r'[/\\]')).last;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: compact
              ? const EdgeInsets.symmetric(horizontal: 8)
              : const EdgeInsets.symmetric(horizontal: 16),
          leading: _BackgroundPreview(path: path, compact: compact),
          title: Text('背景图片', style: theme.textTheme.titleMedium),
          subtitle: Text(
            name ?? '未设置',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: compact ? 8 : 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              FilledButton.tonalIcon(
                onPressed: () => _pick(context),
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(path == null ? '选择图片' : '更换图片'),
              ),
              if (path != null)
                TextButton.icon(
                  onPressed: () => controller.setBackgroundImage(null),
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('移除'),
                ),
            ],
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? 8 : 16,
            compact ? 0 : 8,
            compact ? 8 : 16,
            0,
          ),
          child: Row(
            children: [
              Text('不透明度', style: theme.textTheme.bodyMedium),
              Expanded(
                child: Slider(
                  value: controller.backgroundOpacity,
                  // 0 would make the setting indistinguishable from "off" while
                  // the picture is still loaded, so the track starts a little
                  // above it and tops out below fully opaque, which would bury
                  // the page content.
                  min: 0.05,
                  max: 0.9,
                  divisions: 17,
                  label: '${(controller.backgroundOpacity * 100).round()}%',
                  onChanged: path == null
                      ? null
                      : controller.setBackgroundOpacity,
                ),
              ),
              SizedBox(
                width: 44,
                child: Text(
                  '${(controller.backgroundOpacity * 100).round()}%',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Small rounded thumbnail of the current wallpaper.
class _BackgroundPreview extends StatelessWidget {
  const _BackgroundPreview({required this.path, required this.compact});

  final String? path;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final side = compact ? 28.0 : 40.0;
    final file = path == null ? null : File(path!);
    final hasImage = file != null && file.existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: SizedBox.square(
        dimension: side,
        child: hasImage
            ? Image.file(file, fit: BoxFit.cover)
            : ColoredBox(
                color: theme.colorScheme.surfaceContainerHighest,
                child: Icon(
                  Icons.wallpaper_outlined,
                  size: compact ? 14 : 20,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
      ),
    );
  }
}
