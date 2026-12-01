import 'package:flutter/material.dart';
import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get light {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.navy,
      onPrimary: Colors.white,
      primaryContainer: AppColors.lightPrimaryContainer,
      onPrimaryContainer: Color(0xFFA5D3B0),
      secondary: Color(0xFF7D5808),
      onSecondary: Colors.white,
      secondaryContainer: Color(0xFFFCCA73),
      onSecondaryContainer: Color(0xFF775302),
      tertiary: Color(0xFF5D2F36),
      onTertiary: Colors.white,
      tertiaryContainer: Color(0xFF78454C),
      onTertiaryContainer: Color(0xFFFAB6BE),
      error: Color(0xFFBA1A1A),
      onError: Colors.white,
      errorContainer: Color(0xFFFFDAD6),
      onErrorContainer: Color(0xFF93000A),
      surface: AppColors.pearl,
      onSurface: AppColors.charcoal,
      onSurfaceVariant: Color(0xFF414942),
      outline: Color(0xFF727972),
      outlineVariant: Color(0xFFC1C8C0),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFF2F312E),
      onInverseSurface: Color(0xFFF0F1ED),
      inversePrimary: Color(0xFFA4D1AF),
      surfaceTint: AppColors.navy,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.pearl,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.pearl,
        foregroundColor: AppColors.charcoal,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: AppColors.charcoal,
          fontSize: 21,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.pearlCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.pearlCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: const TextStyle(color: AppColors.muted, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.navy, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: AppColors.pearlCard,
        indicatorColor: AppColors.navy.withValues(alpha: 0.10),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          return TextStyle(
            fontSize: 10,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w800
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.navy
                : AppColors.muted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
          size: 21,
          color: states.contains(WidgetState.selected)
              ? AppColors.navy
              : AppColors.muted,
        )),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.w800),
        headlineMedium: TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.w800),
        titleLarge: TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.w800, fontSize: 19),
        titleMedium: TextStyle(color: AppColors.charcoal, fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: AppColors.charcoal, height: 1.65),
        bodyMedium: TextStyle(color: AppColors.charcoal, height: 1.5),
        bodySmall: TextStyle(color: AppColors.muted, height: 1.45),
        labelLarge: TextStyle(color: AppColors.navy, fontWeight: FontWeight.w700),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  static ThemeData get dark {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: Color(0xFFA4D1AF),
      onPrimary: Color(0xFF0D3820),
      primaryContainer: Color(0xFF335C41),
      onPrimaryContainer: Color(0xFFA5D3B0),
      secondary: Color(0xFFF0BF6A),
      onSecondary: Color(0xFF422C00),
      secondaryContainer: Color(0xFF745000),
      onSecondaryContainer: Color(0xFFF8C570),
      tertiary: Color(0xFFF9B5BC),
      onTertiary: Color(0xFF4E232A),
      tertiaryContainer: Color(0xFF78454C),
      onTertiaryContainer: Color(0xFFFAB6BE),
      error: Color(0xFFFFB4AB),
      onError: Color(0xFF690005),
      errorContainer: Color(0xFF93000A),
      onErrorContainer: Color(0xFFFFDAD6),
      surface: AppColors.darkBackground,
      onSurface: Color(0xFFE2E3DF),
      onSurfaceVariant: Color(0xFFC1C8C0),
      outline: Color(0xFF8B938B),
      outlineVariant: Color(0xFF414942),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: Color(0xFFE2E3DF),
      onInverseSurface: Color(0xFF2F312E),
      inversePrimary: Color(0xFF3E674B),
      surfaceTint: Color(0xFFA4D1AF),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.darkBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.darkBackground,
        foregroundColor: Color(0xFFE2E3DF),
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: Color(0xFFE2E3DF),
          fontSize: 21,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF414942)),
        ),
      ),
      dividerTheme: const DividerThemeData(color: Color(0xFF414942)),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: const TextStyle(color: AppColors.darkMuted, fontSize: 13),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF414942)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFA4D1AF), width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: AppColors.darkSurface,
        indicatorColor: const Color(0xFFA4D1AF).withValues(alpha: 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w800
              : FontWeight.w500,
          color: states.contains(WidgetState.selected)
              ? const Color(0xFFA4D1AF)
              : AppColors.darkMuted,
        )),
      ),
      textTheme: const TextTheme(
        headlineLarge: TextStyle(color: Color(0xFFE2E3DF), fontWeight: FontWeight.w800),
        headlineMedium: TextStyle(color: Color(0xFFE2E3DF), fontWeight: FontWeight.w800),
        titleLarge: TextStyle(color: Color(0xFFE2E3DF), fontWeight: FontWeight.w800, fontSize: 19),
        titleMedium: TextStyle(color: Color(0xFFE2E3DF), fontWeight: FontWeight.w700),
        bodyLarge: TextStyle(color: Color(0xFFE2E3DF), height: 1.65),
        bodyMedium: TextStyle(color: Color(0xFFE2E3DF), height: 1.5),
        bodySmall: TextStyle(color: AppColors.darkMuted, height: 1.45),
        labelLarge: TextStyle(color: Color(0xFFA4D1AF), fontWeight: FontWeight.w700),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
