import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/window_title_bar.dart';
import 'app_services.dart';
import 'desktop_window.dart';
import 'main_shell.dart';

class PomodoroApp extends StatelessWidget {
  const PomodoroApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: services.timer),
        ChangeNotifierProvider.value(value: services.todoStore),
        ChangeNotifierProvider.value(value: services.statsStore),
        ChangeNotifierProvider.value(value: services.chimePlayer),
        ChangeNotifierProvider.value(value: services.musicController),
        ChangeNotifierProvider.value(value: services.settingsController),
      ],
      child: MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
        // The UI is still mostly hard-coded Chinese; keep the Chinese default
        // until the string migration is complete enough to follow the system
        // locale without mixing languages.
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
        home: const DesktopRoot(),
      ),
    );
  }
}

/// Root widget: a slim self-drawn [WindowTitleBar] pinned on top of the app's
/// normal content ([MainShell]) on desktop.
///
/// The bar stays out of the tree everywhere else. It only exists because
/// [configureDesktopWindow] hides the OS title bar on desktop; on web/mobile
/// (and on a 160dp watch in particular) it would just steal a strip of an
/// already tiny viewport while providing no window controls.
class DesktopRoot extends StatelessWidget {
  const DesktopRoot({super.key});

  @override
  Widget build(BuildContext context) {
    if (!showsDesktopTitleBar) return const MainShell();
    return Scaffold(
      body: Column(
        children: const [
          WindowTitleBar(),
          Expanded(child: MainShell()),
        ],
      ),
    );
  }
}
