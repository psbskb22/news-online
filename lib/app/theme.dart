import 'package:material_ui/material_ui.dart';

/// News Online's brand colour: a newsprint red-orange.
const brandColor = Color(0xFFB33B15);

/// The dark theme's background: true black.
const darkBackground = Color(0xFF000000);

/// The app's Material 3 theme for [brightness]. The dark theme sits on
/// true black, with neutral grey layers above it.
ThemeData buildTheme(Brightness brightness) {
  final seeded = ColorScheme.fromSeed(
    seedColor: brandColor,
    brightness: brightness,
  );
  final dark = brightness == Brightness.dark;
  final scheme = dark
      ? seeded.copyWith(
          surface: darkBackground,
          surfaceDim: darkBackground,
          surfaceBright: const Color(0xFF2C2C2C),
          surfaceContainerLowest: darkBackground,
          surfaceContainerLow: const Color(0xFF0D0D0D),
          surfaceContainer: const Color(0xFF141414),
          surfaceContainerHigh: const Color(0xFF1C1C1C),
          surfaceContainerHighest: const Color(0xFF262626),
          onSurface: const Color(0xFFEEEEEE),
          onSurfaceVariant: const Color(0xFFBDBDBD),
          outlineVariant: const Color(0xFF333333),
          surfaceTint: Colors.transparent,
        )
      : seeded;
  final base = ThemeData(
    colorScheme: scheme,
    brightness: brightness,
    scaffoldBackgroundColor: scheme.surface,
  );
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.2,
        letterSpacing: -0.3,
      ),
      headlineSmall: text.headlineSmall?.copyWith(
        fontWeight: FontWeight.w700,
        height: 1.25,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: scheme.surfaceTint,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(
        fontWeight: FontWeight.w800,
        color: scheme.onSurface,
        letterSpacing: -0.2,
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      showCheckmark: false,
    ),
    // In the dark, the bars are black too: one black page, edge to edge.
    navigationBarTheme: dark
        ? NavigationBarThemeData(
            backgroundColor: darkBackground,
            surfaceTintColor: Colors.transparent,
            indicatorColor: scheme.secondaryContainer,
          )
        : null,
    navigationRailTheme: dark
        ? const NavigationRailThemeData(backgroundColor: darkBackground)
        : null,
    bottomSheetTheme: dark
        ? BottomSheetThemeData(
            backgroundColor: scheme.surfaceContainerLow,
            surfaceTintColor: Colors.transparent,
          )
        : null,
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
      },
    ),
  );
}
