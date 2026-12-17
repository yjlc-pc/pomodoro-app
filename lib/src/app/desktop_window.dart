import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

/// Removes the OS-drawn title bar on desktop so the in-app [WindowTitleBar]
/// can render it in the app's own (M3) theme. No-op on web/mobile/tests.
Future<void> configureDesktopWindow() async {
  if (!showsDesktopTitleBar) return;
  await windowManager.ensureInitialized();
  const options = WindowOptions(
    size: Size(1280, 720),
    minimumSize: Size(560, 640),
    center: true,
    titleBarStyle: TitleBarStyle.hidden,
    backgroundColor: Colors.transparent,
  );
  await windowManager.waitUntilReadyToShow(options, () async {
    await windowManager.setAsFrameless();
    await windowManager.show();
  });
}

/// Whether this platform draws the in-app desktop title bar.
bool get showsDesktopTitleBar =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.linux ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.windows);
