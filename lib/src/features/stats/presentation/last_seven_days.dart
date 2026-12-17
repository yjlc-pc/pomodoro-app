import '../domain/focus_stats_store.dart';

const List<String> weekdayLabels = ['一', '二', '三', '四', '五', '六', '日'];

List<int> lastSevenDaysMinutes(FocusStatsStore store, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final byDay = {for (final s in store.dailyStats) s.date: s};
  return [
    for (var i = 6; i >= 0; i--)
      byDay[today.subtract(Duration(days: i))]?.focusMinutes ?? 0,
  ];
}

List<String> lastSevenDaysLabels(DateTime now) {
  return [
    for (var i = 6; i >= 0; i--)
      weekdayLabels[now.subtract(Duration(days: i)).weekday - 1],
  ];
}
