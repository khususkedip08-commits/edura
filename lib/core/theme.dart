import 'package:material_ui/material_ui.dart';

/// EDURA visual identity: Navy, White, and Blue.
/// Clean, minimalist, modern, high-contrast typography without excess decoration.
class EduraColors {
  static const Color navy = Color(0xFF0B1B3B);
  static const Color navyLight = Color(0xFF132952);
  static const Color navySurface = Color(0xFF10203F);
  static const Color blue = Color(0xFF2563EB);
  static const Color blueDark = Color(0xFF1D4ED8);
  static const Color blueSoft = Color(0xFFDBEAFE);
  static const Color sky = Color(0xFF60A5FA);

  // Light neutrals
  static const Color lightBg = Color(0xFFF6F8FC);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightText = Color(0xFF0F172A);
  static const Color lightMuted = Color(0xFF64748B);

  // Dark neutrals
  static const Color darkBg = Color(0xFF081226);
  static const Color darkSurface = Color(0xFF101D36);
  static const Color darkSurfaceElevated = Color(0xFF162746);
  static const Color darkBorder = Color(0xFF23375A);
  static const Color darkText = Color(0xFFF1F5F9);
  static const Color darkMuted = Color(0xFF94A3B8);

  // Semantic accents
  static const Color success = Color(0xFF0F766E);
  static const Color successSoft = Color(0xFFCCFBF1);
  static const Color warning = Color(0xFFB45309);
  static const Color warningSoft = Color(0xFFFEF3C7);
  static const Color danger = Color(0xFFDC2626);
  static const Color dangerSoft = Color(0xFFFEE2E2);
}

class EduraTheme {
  static ThemeData light() {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: EduraColors.navy,
      onPrimary: Colors.white,
      primaryContainer: EduraColors.blueSoft,
      onPrimaryContainer: EduraColors.navy,
      secondary: EduraColors.blue,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFEFF6FF),
      onSecondaryContainer: EduraColors.blueDark,
      tertiary: EduraColors.sky,
      onTertiary: EduraColors.navy,
      error: EduraColors.danger,
      onError: Colors.white,
      surface: EduraColors.lightSurface,
      onSurface: EduraColors.lightText,
      surfaceContainerHighest: Color(0xFFEEF2F7),
      onSurfaceVariant: EduraColors.lightMuted,
      outline: EduraColors.lightBorder,
      outlineVariant: Color(0xFFEDF2F7),
    );

    return _build(
      scheme: scheme,
      scaffoldBg: EduraColors.lightBg,
      cardColor: EduraColors.lightSurface,
      borderColor: EduraColors.lightBorder,
      textColor: EduraColors.lightText,
      mutedColor: EduraColors.lightMuted,
      navBg: EduraColors.lightSurface,
      navSelected: EduraColors.navy,
      navIndicator: EduraColors.blueSoft,
    );
  }

  static ThemeData dark() {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: EduraColors.sky,
      onPrimary: EduraColors.navy,
      primaryContainer: EduraColors.navyLight,
      onPrimaryContainer: Colors.white,
      secondary: EduraColors.blue,
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFF1A335F),
      onSecondaryContainer: Color(0xFFBFDBFE),
      tertiary: EduraColors.sky,
      onTertiary: EduraColors.navy,
      error: Color(0xFFF87171),
      onError: EduraColors.navy,
      surface: EduraColors.darkSurface,
      onSurface: EduraColors.darkText,
      surfaceContainerHighest: EduraColors.darkSurfaceElevated,
      onSurfaceVariant: EduraColors.darkMuted,
      outline: EduraColors.darkBorder,
      outlineVariant: Color(0xFF1C2F52),
    );

    return _build(
      scheme: scheme,
      scaffoldBg: EduraColors.darkBg,
      cardColor: EduraColors.darkSurface,
      borderColor: EduraColors.darkBorder,
      textColor: EduraColors.darkText,
      mutedColor: EduraColors.darkMuted,
      navBg: EduraColors.darkSurface,
      navSelected: Colors.white,
      navIndicator: EduraColors.blue.withValues(alpha: 0.28),
    );
  }

  static ThemeData _build({
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color cardColor,
    required Color borderColor,
    required Color textColor,
    required Color mutedColor,
    required Color navBg,
    required Color navSelected,
    required Color navIndicator,
  }) {
    final textTheme = TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        color: textColor,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        color: textColor,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: textColor,
      ),
      titleMedium: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      titleSmall: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      bodyLarge: TextStyle(
        fontSize: 15,
        height: 1.5,
        color: textColor,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        color: textColor,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        color: mutedColor,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: textColor,
      ),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: mutedColor,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: textColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: textColor,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: borderColor,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.secondary, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: scheme.error),
        ),
        labelStyle: TextStyle(color: mutedColor, fontSize: 14),
        hintStyle: TextStyle(color: mutedColor.withValues(alpha: 0.8), fontSize: 14),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: EduraColors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.brightness == Brightness.light
              ? EduraColors.navy
              : EduraColors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: textColor,
          side: BorderSide(color: borderColor),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: cardColor,
        selectedColor: scheme.primaryContainer,
        side: BorderSide(color: borderColor),
        labelStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor),
        secondaryLabelStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: scheme.onPrimaryContainer,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navBg,
        elevation: 0,
        indicatorColor: navIndicator,
        height: 68,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? navSelected : mutedColor,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? navSelected : mutedColor,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor),
        ),
      ),
    );
  }
}
