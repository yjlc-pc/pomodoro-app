import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/timer/presentation/timer_ring.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

/// The fraction the ring is actually painting right now.
///
/// Read off the [CustomPainter] rather than pixels: `toImage` + colour counting
/// is how the original bug slipped through — it hung the test runner, and a
/// screenshot taken once (as the reference shots are) can't show a ring that
/// never moved. The painter's input *is* the thing that was wrong.
double arcOf(WidgetTester tester) {
  final painter = tester
      .widgetList<CustomPaint>(find.byType(CustomPaint))
      .map((paint) => paint.painter)
      .whereType<TimerRingPainter>()
      .single;
  return painter.remaining;
}

Widget wrap({
  required double remainingFraction,
  String durationLabel = '24:31',
}) => MaterialApp(
  locale: const Locale('zh'),
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  theme: AppTheme.light(),
  home: Scaffold(
    body: Center(
      child: TimerRing(
        remainingFraction: remainingFraction,
        progressColor: AppTheme.light().colorScheme.primary,
        durationLabel: durationLabel,
        phaseLabel: '专注',
      ),
    ),
  ),
);

void main() {
  group('TimerRing', () {
    testWidgets('paints its initial fraction', (tester) async {
      await tester.pumpWidget(wrap(remainingFraction: 1));
      await tester.pumpAndSettle();
      expect(arcOf(tester), 1.0);
    });

    testWidgets('follows the countdown while it ticks', (tester) async {
      // Regression: didUpdateWidget only handled upward jumps, so ordinary
      // downward ticking left _target at its initial value and the arc sat
      // frozen for the whole session.
      await tester.pumpWidget(wrap(remainingFraction: 1));
      await tester.pumpAndSettle();

      for (final fraction in [0.9, 0.75, 0.5, 0.25]) {
        await tester.pumpWidget(wrap(remainingFraction: fraction));
        await tester.pumpAndSettle();
        expect(
          arcOf(tester),
          closeTo(fraction, 0.001),
          reason: 'ring did not follow remainingFraction $fraction',
        );
      }
    });

    testWidgets('keeps following many small steps', (tester) async {
      // A 25 minute session drops ~0.00067 per second: far below the refill
      // threshold, which is exactly the range the old code ignored.
      var fraction = 1.0;
      await tester.pumpWidget(wrap(remainingFraction: fraction));
      await tester.pumpAndSettle();

      for (var tick = 0; tick < 30; tick++) {
        fraction -= 0.0007;
        await tester.pumpWidget(wrap(remainingFraction: fraction));
      }
      await tester.pumpAndSettle();
      expect(arcOf(tester), closeTo(fraction, 0.001));
    });

    testWidgets('drains and refills when the phase restarts', (tester) async {
      await tester.pumpWidget(wrap(remainingFraction: 0.02));
      await tester.pumpAndSettle();

      // A reset / new phase snaps the fraction back to 1: drain, hold, refill.
      await tester.pumpWidget(wrap(remainingFraction: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(arcOf(tester), 0.0, reason: 'ring should empty first');

      // Hold lasts 420ms, then it fills back over 220ms.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 300));
      expect(arcOf(tester), closeTo(1.0, 0.001));
    });

    testWidgets('labels the remaining time and the phase', (tester) async {
      await tester.pumpWidget(wrap(remainingFraction: 0.5));
      await tester.pumpAndSettle();
      expect(find.text('24:31'), findsOneWidget);
      expect(find.text('专注'), findsOneWidget);
    });
  });

  group('TimerRingPainter', () {
    test('repaints only when something it draws changes', () {
      final scheme = AppTheme.light().colorScheme;
      TimerRingPainter make({double remaining = 0.5}) => TimerRingPainter(
        remaining: remaining,
        trackColor: scheme.surfaceContainerHighest,
        progressColor: scheme.primary,
        strokeWidth: 12,
      );

      expect(make().shouldRepaint(make()), isFalse);
      expect(make(remaining: 0.5).shouldRepaint(make(remaining: 0.4)), isTrue);
    });
  });
}
