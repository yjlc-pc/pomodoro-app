import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/core/widgets/window_title_bar.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  Widget wrap(Widget child) => MaterialApp(
    locale: const Locale('zh'),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: child),
  );

  testWidgets('shows the title and three window controls that fire callbacks', (
    tester,
  ) async {
    var minimized = 0;
    var maximized = 0;
    var closed = 0;

    await tester.pumpWidget(
      wrap(
        WindowTitleBar(
          title: '番茄钟',
          onMinimize: () => minimized++,
          onMaximize: () => maximized++,
          onClose: () => closed++,
        ),
      ),
    );

    expect(find.text('番茄钟'), findsOneWidget);
    expect(kWindowTitleBarHeight, greaterThan(0));

    // The bar occupies exactly the height the desktop stack reserves for it.
    expect(
      tester.getSize(find.byType(WindowTitleBar)).height,
      kWindowTitleBarHeight,
    );

    await tester.tap(find.byIcon(Icons.remove));
    await tester.tap(find.byIcon(Icons.crop_square));
    await tester.tap(find.byIcon(Icons.close));
    await tester.pump();

    expect(minimized, 1);
    expect(maximized, 1);
    expect(closed, 1);
  });
}
