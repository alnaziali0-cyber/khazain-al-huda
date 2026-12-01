import 'package:flutter/material.dart';

/// Centralized colors migrated from the supplied Google Stitch design tokens.
/// Legacy semantic names are retained so existing feature code keeps compiling.
abstract final class AppColors {
  // Stitch light palette.
  static const navy = Color(0xFF1B442B); // light-primary
  static const navyDeep = Color(0xFF0D2B1A);
  static const navySoft = Color(0xFF335C41); // light-primary-container
  static const gold = Color(0xFFA67C2E); // accent
  static const goldSoft = Color(0xFFE4C17A);
  static const pearl = Color(0xFFF9FAF5); // light-surface
  static const pearlCard = Color(0xFFFFFFFF);
  static const charcoal = Color(0xFF1A1C1A);
  static const muted = Color(0xFF727972);
  static const border = Color(0xFFE1E6DF);

  // Stitch dark palette.
  static const darkBackground = Color(0xFF121412);
  static const darkSurface = Color(0xFF1A1C1A);
  static const darkCard = Color(0xFF1E201E);
  static const darkMuted = Color(0xFFC1C8C0);

  static const lightPrimaryContainer = Color(0xFF335C41);
  static const lightSurfaceVariant = Color(0xFFDDE5DB);
  static const darkSurfaceVariant = Color(0xFF414942);
  static const darkOutline = Color(0xFF8B938B);
}
