import 'package:flutter/material.dart';

// ─── Theme-sensitive color tokens ─────────────────────────────────────────────

/// Per-theme surface/text tokens, injected as a ThemeExtension.
/// Access via `context.colors.*` anywhere in the widget tree.
///
/// Accent, status, and category colors are theme-invariant and
/// remain as static constants on [AppColors].
class AppColorScheme extends ThemeExtension<AppColorScheme> {
  final Color background;
  final Color surface;
  final Color surfaceLight;
  final Color surfaceBorder;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;

  const AppColorScheme({
    required this.background,
    required this.surface,
    required this.surfaceLight,
    required this.surfaceBorder,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
  });

  // ── Warm editorial palette ───────────────────────────────────────────────
  static const AppColorScheme light = AppColorScheme(
    background: Color(0xFFF7F3EC),
    surface: Color(0xFFFFFCF7),
    surfaceLight: Color(0xFFEFE9DE),
    surfaceBorder: Color(0xFFDED8CD),
    textPrimary: Color(0xFF20221E),
    textSecondary: Color(0xFF6F716A),
    textTertiary: Color(0xFF989A92),
  );

  // ── Dark palette — the same warm materials after sunset ─────────────────
  static const AppColorScheme dark = AppColorScheme(
    background: Color(0xFF181A17),
    surface: Color(0xFF22241F),
    surfaceLight: Color(0xFF2C2F29),
    surfaceBorder: Color(0xFF3B3E36),
    textPrimary: Color(0xFFF6F1E8),
    textSecondary: Color(0xFFB9B8AF),
    textTertiary: Color(0xFF86887F),
  );

  @override
  AppColorScheme copyWith({
    Color? background,
    Color? surface,
    Color? surfaceLight,
    Color? surfaceBorder,
    Color? textPrimary,
    Color? textSecondary,
    Color? textTertiary,
  }) {
    return AppColorScheme(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceLight: surfaceLight ?? this.surfaceLight,
      surfaceBorder: surfaceBorder ?? this.surfaceBorder,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textTertiary: textTertiary ?? this.textTertiary,
    );
  }

  @override
  AppColorScheme lerp(AppColorScheme? other, double t) {
    if (other == null) return this;
    return AppColorScheme(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceLight: Color.lerp(surfaceLight, other.surfaceLight, t)!,
      surfaceBorder: Color.lerp(surfaceBorder, other.surfaceBorder, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textTertiary: Color.lerp(textTertiary, other.textTertiary, t)!,
    );
  }
}

/// Ergonomic accessor: `context.colors.background`, `context.colors.accent`, etc.
extension AppColorSchemeX on BuildContext {
  AppColorScheme get colors => Theme.of(this).extension<AppColorScheme>()!;

  Color get accentColor => AppColors.moss;
}

// ─── Theme-invariant colors ───────────────────────────────────────────────────

/// Static accent, status, and category colors — unchanged across themes.
/// Theme-sensitive surface/text tokens live in [AppColorScheme].
class AppColors {
  AppColors._();

  static const Color moss = Color(0xFF64725B);
  static const Color coral = Color(0xFFDF7057);
  static const Color butter = Color(0xFFE7C966);
  static const Color accent = moss;
  static const Color accentLight = Color(0xFF819078);
  static const Color accentDark = Color(0xFF4E5B47);

  // Status
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFB94A48);
  static const Color info = Color(0xFF3B82F6);

  // Category (clothing)
  static const Color categoryTop = Color(0xFF3B82F6);
  static const Color categoryBottom = Color(0xFF22C55E);
  static const Color categoryDress = Color(0xFFEC4899);
  static const Color categoryOuterwear = Color(0xFFF59E0B);
  static const Color categoryFootwear = Color(0xFF8B5CF6);
  static const Color categoryAccessory = Color(0xFF06B6D4);
}

// ─── Typography ───────────────────────────────────────────────────────────────

/// Text styles with NO hardcoded colors — colors flow from DefaultTextStyle
/// or are applied via copyWith(color: context.colors.*) at the callsite.
class AppTypography {
  AppTypography._();

  static const String fontFamily = 'OOTDSans';

  static const TextStyle editorialLarge = TextStyle(
    fontFamily: 'OOTDSerif',
    fontFamilyFallback: ['Georgia', 'serif'],
    fontSize: 38,
    height: 1.02,
    fontWeight: FontWeight.w600,
    letterSpacing: -1.0,
  );

  static const TextStyle editorialMedium = TextStyle(
    fontFamily: 'OOTDSerif',
    fontFamilyFallback: ['Georgia', 'serif'],
    fontSize: 30,
    height: 1.08,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.6,
  );

  static const TextStyle displayLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
  );

  static const TextStyle displayMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.5,
  );

  static const TextStyle headlineLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 24,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle headlineMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 20,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle titleLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle titleMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle bodyLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle bodyMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle bodySmall = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle labelLarge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle labelMedium = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.5,
  );
}

// ─── Themes ───────────────────────────────────────────────────────────────────

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _buildTheme(
    scheme: AppColorScheme.light,
    brightness: Brightness.light,
    accent: AppColors.moss,
  );

  static ThemeData get darkTheme => _buildTheme(
    scheme: AppColorScheme.dark,
    brightness: Brightness.dark,
    accent: AppColors.accent,
  );

  static ThemeData _buildTheme({
    required AppColorScheme scheme,
    required Brightness brightness,
    required Color accent,
  }) {
    final isDark = brightness == Brightness.dark;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      // Let the global gradient show through; cards/surfaces still use scheme.surface.
      scaffoldBackgroundColor: scheme.background,

      extensions: [scheme],

      colorScheme: ColorScheme(
        brightness: brightness,
        primary: accent,
        secondary: AppColors.coral,
        surface: scheme.surface,
        error: AppColors.error,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: scheme.textPrimary,
        onError: Colors.white,
      ),

      // AppBar
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.background,
        foregroundColor: scheme.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.titleLarge.copyWith(
          color: scheme.textPrimary,
        ),
        iconTheme: IconThemeData(color: scheme.textPrimary),
      ),

      // Card
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: scheme.surfaceBorder, width: 1),
        ),
      ),

      // Elevated Button
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: AppTypography.button,
        ),
      ),

      // Outlined Button
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.textPrimary,
          backgroundColor: scheme.surface.withValues(
            alpha: isDark ? 0.22 : 0.72,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          side: BorderSide(
            color: scheme.surfaceBorder.withValues(alpha: isDark ? 0.95 : 1.0),
            width: 1.2,
          ),
          textStyle: AppTypography.button,
        ),
      ),

      // Text Button
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accent,
          textStyle: AppTypography.button,
        ),
      ),

      // Input Decoration
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.surfaceBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.surfaceBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        labelStyle: AppTypography.bodyMedium.copyWith(
          color: scheme.textSecondary,
        ),
        hintStyle: AppTypography.bodyMedium.copyWith(
          color: scheme.textTertiary,
        ),
      ),

      // Chip
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surface,
        selectedColor: accent,
        disabledColor: scheme.surfaceLight,
        checkmarkColor: Colors.white,
        labelStyle: AppTypography.labelMedium.copyWith(
          color: scheme.textSecondary,
        ),
        secondaryLabelStyle: AppTypography.labelMedium.copyWith(
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(color: scheme.surfaceBorder),
        ),
      ),

      // Bottom Navigation Bar
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: scheme.surface,
        selectedItemColor: accent,
        unselectedItemColor: scheme.textTertiary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
      ),

      // FAB
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accent,
        foregroundColor: Colors.white,
        elevation: 4,
      ),

      // Divider
      dividerTheme: DividerThemeData(color: scheme.surfaceBorder, thickness: 1),

      // Provide opaque backgrounds specifically for route transitions
      // This prevents the visual overlap when transparent scaffolds cross
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: _OpaqueZoomPageTransitionsBuilder(),
          TargetPlatform.iOS: _OpaqueCupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}

// ─── SnackBar helper ──────────────────────────────────────────────────────────

extension SnackBarHelper on BuildContext {
  void showSnackBarNow(SnackBar snackBar) {
    ScaffoldMessenger.of(this)
      ..clearSnackBars()
      ..showSnackBar(snackBar);
  }
}

// ─── Route Transitions ────────────────────────────────────────────────────────

class AppGradientBackground extends StatelessWidget {
  final Widget child;
  const AppGradientBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(color: context.colors.background, child: child);
  }
}

class _OpaqueCupertinoPageTransitionsBuilder extends PageTransitionsBuilder {
  const _OpaqueCupertinoPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return const CupertinoPageTransitionsBuilder().buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      AppGradientBackground(child: child),
    );
  }
}

class _OpaqueZoomPageTransitionsBuilder extends PageTransitionsBuilder {
  const _OpaqueZoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return const ZoomPageTransitionsBuilder().buildTransitions(
      route,
      context,
      animation,
      secondaryAnimation,
      AppGradientBackground(child: child),
    );
  }
}
