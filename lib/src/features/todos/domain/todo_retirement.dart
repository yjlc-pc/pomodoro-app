import 'todo_item.dart';

/// Days after completion before a done todo is retired from the wide layouts.
const int kDoneRetirementDays = 30;

/// Whether a completed todo is still visible in the wide (desktop) layouts.
///
/// The entry itself stays in storage — the narrow list and history are
/// untouched — it just drops out of the desktop done grid/list once it has been
/// finished for [kDoneRetirementDays] days. Older entries that predate
/// `completedAt` fall back to their creation date.
bool isDoneVisibleInWideLayout(TodoItem item, {DateTime? now}) {
  final reference = item.completedAt ?? item.createdAt;
  final elapsed = (now ?? DateTime.now()).difference(reference);
  return elapsed.inDays < kDoneRetirementDays;
}
