import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to the Android-native side of the app (`lib/src/...` counterpart of
/// MainActivity's `dev.pomodoro/native` channel).
///
/// On every other platform these helpers are inert so callers can stay
/// platform-agnostic. `dart:io` is safe here because the project only targets
/// desktop and Android; web is guarded by [kIsWeb].
class AndroidNative {
  AndroidNative._();

  static const MethodChannel _channel = MethodChannel('dev.pomodoro/native');

  /// True on a real Android device (not in host widget tests).
  static bool get isAndroid {
    if (kIsWeb) return false;
    try {
      return Platform.isAndroid;
    } catch (_) {
      return false;
    }
  }

  /// Opens the SAF folder picker, copies the chosen audio files into app
  /// private storage and returns the local folder path (null when cancelled).
  static Future<String?> pickMusicFolder() async {
    if (!isAndroid) return null;
    try {
      return await _channel.invokeMethod<String>('pickMusicFolder');
    } catch (_) {
      return null;
    }
  }

  /// Android 13+ needs a runtime grant before any notification can appear.
  static Future<void> requestNotificationPermission() async {
    if (!isAndroid) return;
    try {
      await _channel.invokeMethod<void>('requestNotificationPermission');
    } catch (_) {
      // Older devices / tests have no runtime permission to ask for.
    }
  }
}
