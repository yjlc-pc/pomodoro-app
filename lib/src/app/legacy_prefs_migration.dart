import 'dart:convert';
import 'dart:io' show File, Platform;

import 'package:flutter/foundation.dart';

/// One-time repair for the 0.1.0 Linux app-id rename: earlier builds stored
/// preferences under the old GTK application ids, so copy any missing keys
/// from those legacy stores into the current one before SharedPreferences
/// loads. Existing keys in the current store always win.
Future<void> migrateLegacyLinuxPrefs() async {
  if (kIsWeb || !Platform.isLinux) return;
  try {
    final env = Platform.environment;
    final home = env['HOME'];
    final dataHome = env['XDG_DATA_HOME'];
    if (home == null && (dataHome == null || dataHome.isEmpty)) return;
    final base = (dataHome != null && dataHome.isNotEmpty)
        ? dataHome
        : '$home/.local/share';
    final current = File('$base/dev.pomodoro.app/shared_preferences.json');
    final merged = <String, dynamic>{};
    if (current.existsSync()) {
      final decoded = jsonDecode(current.readAsStringSync());
      if (decoded is Map<String, dynamic>) merged.addAll(decoded);
    }
    var changed = false;
    for (final legacyId in const [
      'dev.tomato.tomato',
      'dev.pomodoro.pomodoro_app',
    ]) {
      final legacy = File('$base/$legacyId/shared_preferences.json');
      if (!legacy.existsSync()) continue;
      final decoded = jsonDecode(legacy.readAsStringSync());
      if (decoded is! Map<String, dynamic>) continue;
      decoded.forEach((key, value) {
        if (!merged.containsKey(key)) {
          merged[key] = value;
          changed = true;
        }
      });
    }
    if (changed) {
      await current.parent.create(recursive: true);
      await current.writeAsString(jsonEncode(merged));
    }
  } catch (_) {
    // Migration is best-effort; a failure must never block startup.
  }
}
