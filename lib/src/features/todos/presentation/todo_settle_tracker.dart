import 'dart:async';

import 'package:flutter/foundation.dart';

/// Tracks todos that were just ticked and must stay in their previous section
/// until the check animation finishes.
///
/// The store re-sorts the list the instant [TodoStore.toggle] runs; letting the
/// row teleport to the done section at the same time as the checkbox plays its
/// 340 ms fill+tick animation makes the two motions fight. Keeping that timing
/// here leaves the panel state focused on layout.
class TodoSettleTracker {
  TodoSettleTracker({
    required this.onChanged,
    this.delay = const Duration(milliseconds: 420),
  });

  /// Called once per row that finishes settling.
  final VoidCallback onChanged;
  final Duration delay;

  final Map<String, Timer> _timers = <String, Timer>{};

  /// Ids currently held in the pending section.
  Set<String> get settlingIds => _timers.keys.toSet();

  /// Keeps [id] in the pending section for [delay], then notifies.
  void markDone(String id) {
    _timers.remove(id)?.cancel();
    _timers[id] = Timer(delay, () {
      _timers.remove(id);
      onChanged();
    });
  }

  /// Drops any pending settle for [id] (e.g. it was unticked again).
  void clear(String id) {
    _timers.remove(id)?.cancel();
  }

  void dispose() {
    for (final timer in _timers.values) {
      timer.cancel();
    }
    _timers.clear();
  }
}
