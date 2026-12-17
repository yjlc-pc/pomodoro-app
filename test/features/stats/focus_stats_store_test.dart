import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/stats/domain/focus_stats_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Fixed "now" makes every window boundary (day / week / month) exact.
void main() {
  late DateTime now;
  DateTime clock() => now;

  setUp(() {
    // A Monday, so week and month windows both align with it.
    now = DateTime(2024, 1, 15, 12, 0, 0);
  });

  DateTime day(int offset) => DateTime(2024, 1, 15 + offset);
  DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

  Future<SharedPreferences> prefsWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return SharedPreferences.getInstance();
  }

  test('records accumulate per day and in the totals', () {
    final store = FocusStatsStore(clock: clock);
    store.record(day(0), 25);
    store.record(day(0), 25);
    store.record(day(-1), 50);

    expect(store.totalPomodoroCount, 3);
    expect(store.totalFocusMinutes, 100);
    final today = store.dailyStats.singleWhere((s) => s.date == dayOf(day(0)));
    expect(today.pomodoroCount, 2);
    expect(today.focusMinutes, 50);
  });

  test('keeps ten years, both when recording and when loading', () async {
    final store = FocusStatsStore(clock: clock);
    store.record(day(0), 25);
    store.record(day(-100), 25);
    // A hundred days back is still inside the window: the history page offers
    // 「显示更早的」 for exactly this, so an old record has to survive.
    expect(
      store.dailyStats.map((s) => s.date),
      [day(-100), day(0)]..sort((a, b) => a.compareTo(b)),
    );

    final prefs = await prefsWith({
      'focus_stats_v1': jsonEncode({
        '2010-01-01': {'count': 5, 'minutes': 100},
        '2023-06-01': {'count': 11, 'minutes': 275},
        '2024-01-15': {'count': 1, 'minutes': 25},
      }),
    });
    final loaded = FocusStatsStore(clock: clock);
    await loaded.load(prefs);
    // 2010 is past the ten-year window and is dropped; the other two stay.
    expect(loaded.totalPomodoroCount, 12);
    expect(loaded.totalFocusMinutes, 300);
  });

  test('round-trips through storage, and tolerates corrupted JSON', () async {
    final prefs = await prefsWith({});
    final a = FocusStatsStore(clock: clock);
    await a.load(prefs);
    a.record(day(0), 25);
    a.record(day(-1), 50);
    await a.save(prefs);

    final b = FocusStatsStore(clock: clock);
    await b.load(prefs);
    expect(b.totalPomodoroCount, 2);
    expect(b.totalFocusMinutes, 75);

    final broken = await prefsWith({'focus_stats_v1': '{{{ not json'});
    final c = FocusStatsStore(clock: clock);
    await c.load(broken);
    expect(c.totalPomodoroCount, 0);
    expect(c.dailyStats, isEmpty);
  });

  group('streak', () {
    test('counts consecutive active days, measuring from yesterday when today '
        'is still empty', () {
      final store = FocusStatsStore(clock: clock);
      store.record(day(-1), 25);
      store.record(day(-2), 25);
      expect(store.currentStreak, 2);

      store.record(day(0), 25);
      expect(store.currentStreak, 3);

      // A missing day in the middle breaks it.
      store.record(day(-4), 25);
      expect(store.currentStreak, 3);
    });

    test('is zero without activity', () {
      expect(FocusStatsStore(clock: clock).currentStreak, 0);
    });
  });

  test(
    'week windows are rolling 7 days, month windows are calendar months',
    () {
      final store = FocusStatsStore(clock: clock);
      store.record(day(0), 25);
      store.record(day(-1), 25);
      store.record(day(-6), 25);
      store.record(day(-7), 25);
      store.record(day(-14), 50);

      expect(store.weekSummary().pomodoroCount, 3); // today, -1, -6
      expect(store.previousWeekSummary().pomodoroCount, 1); // only -7
      expect(store.previousWeekSummary().focusMinutes, 25);

      final months = FocusStatsStore(clock: clock)
        ..record(DateTime(2024, 1, 31), 25)
        ..record(DateTime(2023, 12, 31), 50);
      expect(months.monthSummary().pomodoroCount, 1);
      expect(months.previousMonthSummary().pomodoroCount, 1);
      expect(months.previousMonthSummary().focusMinutes, 50);
    },
  );

  test('changePercent is relative to the previous period, null when empty', () {
    expect(
      FocusStatsStore.changePercent(
        const PeriodSummary(pomodoroCount: 4, focusMinutes: 100),
        const PeriodSummary.empty(),
      ),
      isNull,
    );
    expect(
      FocusStatsStore.changePercent(
        const PeriodSummary(pomodoroCount: 2, focusMinutes: 100),
        const PeriodSummary(pomodoroCount: 1, focusMinutes: 50),
      ),
      100.0,
    );
  });

  test('weekly buckets start on their Monday and never share a day', () {
    // Regression: boundaries used to be computed by subtracting a Duration from
    // a wall-clock `now`, so a week's Monday 00:00 fell before the computed
    // start (12:00) and was silently dropped.
    final store = FocusStatsStore(clock: clock)
      ..record(DateTime(2024, 1, 14), 25) // Sunday, closes bucket 1
      ..record(DateTime(2024, 1, 15), 25); // Monday, opens bucket 0

    final weeks = store.weeklySummaries(count: 2);

    expect(weeks[0].start, DateTime(2024, 1, 15));
    expect(weeks[0].summary.pomodoroCount, 1);
    expect(weeks[1].start, DateTime(2024, 1, 8));
    expect(weeks[1].summary.pomodoroCount, 1);

    for (final week in store.weeklySummaries(count: 8)) {
      expect(week.start.weekday, DateTime.monday);
      expect(
        week.start,
        DateTime(week.start.year, week.start.month, week.start.day),
      );
    }
  });

  test('buckets are newest-first and include empty periods', () {
    final store = FocusStatsStore(clock: clock)
      ..record(DateTime(2024, 1, 15), 25);

    final weeks = store.weeklySummaries(count: 4);
    expect(weeks, hasLength(4));
    expect(weeks[0].summary.pomodoroCount, 1);
    expect(weeks.skip(1).map((w) => w.summary.pomodoroCount), everyElement(0));
    expect(weeks[1].start, weeks[0].start.subtract(const Duration(days: 7)));

    final months = store.monthlySummaries(count: 3);
    expect(months, hasLength(3));
    expect(months[0].start, DateTime(2024, 1, 1));
    expect(months[0].summary.pomodoroCount, 1); // the first of the month counts
    expect(months.skip(1).map((m) => m.summary.pomodoroCount), everyElement(0));
  });
}
