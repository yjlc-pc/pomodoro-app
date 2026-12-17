import 'dart:io';

import 'package:flutter/material.dart';

/// Paints an optional wallpaper behind the app's pages.
///
/// The image sits *behind* [child] and above an opaque base colour, so the
/// surrounding chrome (navigation bar, rail, window title bar) never sees it —
/// only the four page bodies do. That is also why the caller is expected to
/// hand [child] a theme whose `surface` role is transparent: the pages paint
/// their own Scaffold and AppBar with `surface`, so making that role
/// transparent is what lets the wallpaper through, while every other container
/// role (`surfaceContainer*`, `primary*`, …) is left untouched and stays
/// opaque.
///
/// [opacity] is applied to the image, not to [child]: the pages are always
/// fully opaque on top of the wallpaper, which keeps text contrast independent
/// of how strong the picture is.
class PageBackdrop extends StatelessWidget {
  const PageBackdrop({
    super.key,
    required this.path,
    required this.opacity,
    required this.baseColor,
    required this.child,
  });

  /// Absolute path of the image, or null to fall back to [baseColor] alone.
  final String? path;

  /// Image opacity in `0.0..1.0`.
  final double opacity;

  /// The opaque colour shown where the image is not, and behind its
  /// translucency. Resolved by the caller from the *outer* theme, because the
  /// inner theme's `surface` is transparent by the time we get here.
  final Color baseColor;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final image = path;
    return Stack(
      fit: StackFit.expand,
      children: [
        // Always painted: with a translucent image and a transparent page,
        // something opaque has to sit underneath or the pages would fall
        // through to whatever is behind the window.
        ColoredBox(color: baseColor),
        if (image != null)
          Positioned.fill(
            child: Opacity(
              opacity: opacity.clamp(0.0, 1.0),
              child: Image.file(
                File(image),
                fit: BoxFit.cover,
                // A wallpaper that moved or was deleted is not worth an error
                // widget over the whole app: fall back to the base colour.
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
                // Decoding at display size keeps a 4000px photo from costing
                // 60MB of raster memory for a phone-sized window.
                cacheWidth: 2048,
              ),
            ),
          ),
        child,
      ],
    );
  }
}
