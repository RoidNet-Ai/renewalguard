import 'package:material_ui/material_ui.dart';

import '../data/spec.dart';

/// Colours come from the app's spec, so two apps in the same family never
/// share a palette. Everything else (shape, type, spacing) is shared on
/// purpose: it is the same hand, not the same app.
class Palette {
  const Palette({
    required this.paper,
    required this.card,
    required this.cardDeep,
    required this.ink,
    required this.inkSoft,
    required this.primary,
    required this.primarySoft,
    required this.accent,
    required this.accentSoft,
    required this.line,
  });

  final Color paper;
  final Color card;
  final Color cardDeep;
  final Color ink;
  final Color inkSoft;
  final Color primary;
  final Color primarySoft;
  final Color accent;
  final Color accentSoft;
  final Color line;

  static Color _hex(String value, Color fallback) {
    var v = value.trim().replaceAll('#', '');
    if (v.length == 6) v = 'FF$v';
    final parsed = int.tryParse(v, radix: 16);
    return parsed == null ? fallback : Color(parsed);
  }

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t) ?? a;

  static Palette of(AppSpec spec, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final base = _hex(spec.palettePaper, const Color(0xFFF6F3EC));
    final inkBase = _hex(spec.paletteInk, const Color(0xFF1A1712));
    final primary = _hex(spec.palettePrimary, const Color(0xFF12564A));
    final accent = _hex(spec.paletteAccent, const Color(0xFFC0872B));

    if (!dark) {
      return Palette(
        paper: base,
        card: _mix(base, Colors.white, 0.72),
        cardDeep: _mix(base, inkBase, 0.07),
        ink: inkBase,
        inkSoft: _mix(inkBase, base, 0.30),
        primary: primary,
        primarySoft: _mix(primary, base, 0.84),
        accent: accent,
        accentSoft: _mix(accent, base, 0.82),
        line: _mix(inkBase, base, 0.86),
      );
    }
    final darkPaper = _mix(inkBase, const Color(0xFF0B0D12), 0.55);
    return Palette(
      paper: darkPaper,
      card: _mix(darkPaper, Colors.white, 0.07),
      cardDeep: _mix(darkPaper, Colors.white, 0.13),
      ink: _mix(Colors.white, base, 0.10),
      inkSoft: _mix(Colors.white, darkPaper, 0.45),
      primary: _mix(primary, Colors.white, 0.45),
      primarySoft: _mix(primary, darkPaper, 0.72),
      accent: _mix(accent, Colors.white, 0.35),
      accentSoft: _mix(accent, darkPaper, 0.72),
      line: _mix(Colors.white, darkPaper, 0.82),
    );
  }
}

class AppType {
  static const String sansEn = 'Noto Sans';
  static const String sansAr = 'Almarai';

  static String bodyFamily(bool arabic) => arabic ? sansAr : sansEn;
  static String displayFamily(bool arabic) => bodyFamily(arabic);
  static FontWeight displayWeight(bool arabic) =>
      arabic ? FontWeight.w800 : FontWeight.w700;
  static List<String> fallbackFor(bool arabic) =>
      arabic ? const [sansEn] : const [sansAr];
}

class AppTheme {
  static ThemeData build(AppSpec spec, Brightness brightness, {bool arabic = false}) {
    final p = Palette.of(spec, brightness);
    final dark = brightness == Brightness.dark;
    final family = AppType.bodyFamily(arabic);
    final fallback = AppType.fallbackFor(arabic);

    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: dark ? p.paper : const Color(0xFFF8FCFA),
      primaryContainer: p.primarySoft,
      onPrimaryContainer: p.ink,
      secondary: p.accent,
      onSecondary: dark ? p.paper : const Color(0xFF2C1B0C),
      secondaryContainer: p.accentSoft,
      onSecondaryContainer: p.ink,
      tertiary: p.accent,
      onTertiary: dark ? p.paper : const Color(0xFF2C1B0C),
      tertiaryContainer: p.accentSoft,
      onTertiaryContainer: p.ink,
      error: const Color(0xFF8C3B34),
      onError: const Color(0xFFFFF7F5),
      surface: p.paper,
      onSurface: p.ink,
      surfaceContainerHighest: p.cardDeep,
      onSurfaceVariant: p.inkSoft,
      outline: p.line,
      outlineVariant: p.line,
      shadow: const Color(0x1A000000),
      scrim: const Color(0x66000000),
      inverseSurface: p.ink,
      onInverseSurface: p.paper,
      inversePrimary: p.primarySoft,
    );

    TextStyle t(
      double size, {
      FontWeight weight = FontWeight.w400,
      double height = 1.5,
      double spacing = 0,
      Color? color,
    }) =>
        TextStyle(
          fontFamily: family,
          fontFamilyFallback: fallback,
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? p.ink,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: family,
      scaffoldBackgroundColor: p.paper,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _FadeSlideTransitions(),
          TargetPlatform.iOS: _FadeSlideTransitions(),
          TargetPlatform.macOS: _FadeSlideTransitions(),
          TargetPlatform.windows: _FadeSlideTransitions(),
          TargetPlatform.linux: _FadeSlideTransitions(),
        },
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: p.line),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: p.ink),
        titleTextStyle: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontWeight: AppType.displayWeight(arabic),
          fontSize: 22,
          color: p.ink,
        ),
      ),
      textTheme: TextTheme(
        displayLarge: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontSize: 38,
          height: 1.1,
          fontWeight: AppType.displayWeight(arabic),
          color: p.ink,
        ),
        headlineMedium: TextStyle(
          fontFamily: AppType.displayFamily(arabic),
          fontFamilyFallback: fallback,
          fontSize: 25,
          height: 1.2,
          fontWeight: AppType.displayWeight(arabic),
          color: p.ink,
        ),
        titleLarge: t(19, weight: FontWeight.w700, height: 1.25),
        titleMedium: t(16.5, weight: FontWeight.w700, height: 1.3),
        bodyLarge: t(16, height: 1.55),
        bodyMedium: t(15, height: 1.55, color: p.inkSoft),
        bodySmall: t(13.2, height: 1.5, color: p.inkSoft),
        titleSmall: t(14.5, weight: FontWeight.w700, height: 1.35),
        labelLarge: t(15, weight: FontWeight.w700, height: 1.2),
        labelMedium: t(12.5, weight: FontWeight.w700, spacing: 0.5),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: t(16, weight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          side: BorderSide(color: p.line),
          foregroundColor: p.primary,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          textStyle: t(15.5, weight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.primary,
          textStyle: t(15, weight: FontWeight.w700),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 64,
        backgroundColor: p.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: p.primarySoft,
        labelTextStyle: WidgetStatePropertyAll(t(11.5, weight: FontWeight.w700)),
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected) ? p.primary : p.inkSoft,
          ),
        ),
      ),
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: p.ink,
        contentTextStyle: t(14.5, color: p.paper),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.cardDeep,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.primary, width: 1.6),
        ),
      ),
    );
  }
}

/// A pushed screen fades up a few pixels as it arrives. The default platform
/// transition zooms the whole page, which on a list of records reads as a
/// jump; this one keeps the eye on the row that was tapped and settles in
/// 220ms, so opening a record and coming back feels like one movement.
class _FadeSlideTransitions extends PageTransitionsBuilder {
  const _FadeSlideTransitions();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(parent: curved, curve: const Interval(0.1, 1)),
      ),
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.03),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  }
}
