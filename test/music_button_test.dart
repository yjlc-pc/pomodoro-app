import 'package:flutter/material.dart';
import 'package:m3e_player/m3e_player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pomodoro_app/src/features/music/domain/music_controller.dart';
import 'package:pomodoro_app/src/core/theme/app_theme.dart';
import 'package:pomodoro_app/src/features/music/presentation/music_button.dart';
import 'package:provider/provider.dart';
import 'package:pomodoro_app/l10n/app_localizations.dart';

void main() {
  testWidgets('an empty library still offers a way into the settings', (
    tester,
  ) async {
    final music = MusicController(
      player: PlayerController(NoopPlaybackEngine()),
    );
    addTearDown(music.dispose);
    var opened = false;

    await tester.pumpWidget(
      ChangeNotifierProvider<MusicController>.value(
        value: music,
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          theme: AppTheme.light(),
          home: Scaffold(
            appBar: AppBar(
              actions: [MusicButton(onOpenSettings: () => opened = true)],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    // Empty, not hidden: the button is how a first folder gets added.
    expect(music.hasTracks, isFalse);
    expect(find.byIcon(Icons.music_note_outlined), findsOneWidget);

    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();

    // The sheet explains the model instead of showing dead transport controls.
    expect(find.text('还没有音乐'), findsOneWidget);
    await tester.tap(find.text('去设置添加'));
    await tester.pumpAndSettle();
    expect(opened, isTrue);
    expect(find.text('还没有音乐'), findsNothing);
  });
}
