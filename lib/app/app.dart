import 'package:just_di/just_di.dart';
import 'package:just_signals/just_signals.dart';
import 'package:material_ui/material_ui.dart';
import 'package:news_online/app/state/settings.dart';
import 'package:news_online/app/theme.dart';
import 'package:news_online/app/ui/onboarding_page.dart';
import 'package:news_online/app/ui/shell.dart';

/// News Online: the topic picker on first run, then the app.
class NewsOnlineApp extends StatelessWidget {
  const NewsOnlineApp({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = JustDi.get<AppSettings>();
    return SignalBuilder<ThemeMode>(
      signal: settings.themeMode,
      builder: (context, mode, _) => MaterialApp(
        title: 'News Online',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: mode,
        home: SignalBuilder<bool>(
          signal: settings.onboarded,
          builder: (context, onboarded, _) =>
              onboarded ? const Shell() : const OnboardingPage(),
        ),
      ),
    );
  }
}
