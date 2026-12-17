import 'dart:ui' show CheckedState;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/core/widgets/animated_check.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  Widget wrap({required bool checked, required ValueChanged<bool> onChanged}) {
    return MaterialApp(
      locale: const Locale('zh'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: AnimatedCheck(checked: checked, onChanged: onChanged),
        ),
      ),
    );
  }

  testWidgets('reports the value the box should now hold, both ways', (
    tester,
  ) async {
    final seen = <bool>[];
    await tester.pumpWidget(wrap(checked: false, onChanged: seen.add));
    await tester.tap(find.byType(AnimatedCheck));
    await tester.pump();
    expect(seen, [true]);

    await tester.pumpWidget(wrap(checked: true, onChanged: seen.add));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AnimatedCheck));
    await tester.pump();
    expect(seen, [true, false]);
  });

  testWidgets('drives a real two-beat animation instead of swapping states', (
    tester,
  ) async {
    var checked = false;
    await tester.pumpWidget(
      wrap(checked: checked, onChanged: (v) => checked = v),
    );
    expect(tester.binding.transientCallbackCount, 0);

    await tester.tap(find.byType(AnimatedCheck));
    await tester.pumpWidget(wrap(checked: checked, onChanged: (_) {}));

    // A live ticker mid-flight is what distinguishes an animation from an
    // instant state swap.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pumpAndSettle();
    expect(tester.binding.transientCallbackCount, 0);

    // Un-ticking plays the same animation backwards.
    await tester.pumpWidget(wrap(checked: false, onChanged: (_) {}));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('starts filled when already checked, and keeps a 48dp target', (
    tester,
  ) async {
    await tester.pumpWidget(wrap(checked: true, onChanged: (_) {}));

    // A todo completed before first build must not render as an empty box.
    expect(tester.binding.transientCallbackCount, 0);
    final semantics = tester.getSemantics(find.byType(AnimatedCheck));
    expect(semantics.flagsCollection.isChecked, CheckedState.isTrue);

    final box = tester.getSize(find.byType(AnimatedCheck));
    expect(box.width, greaterThanOrEqualTo(48));
    expect(box.height, greaterThanOrEqualTo(48));
  });
}
