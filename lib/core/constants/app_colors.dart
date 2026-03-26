import 'package:flutter/material.dart';

class AppColors {
  // Primary Colors - Client Brand Palette (Blue & Yellow)
  static const Color primary = Color(0xFF015E80); // Primary blue
  static const Color primaryDark = Color(0xFF014C66); // Dark blue
  static const Color primaryLight = Color(0xFFE0F4FA); // Light blue tint

  // Brand Colors
  static const Color brandBlue = Color(0xFF015E80);
  static const Color brandDarkBlue = Color(0xFF014C66);
  static const Color brandYellow = Color(0xFFF6F35F); // Accent yellow
  static const Color brandLightBlue = Color(0xFFE0F4FA);

  // Legacy Cargo Colors (DEPRECATED - replaced with brand blue)
  @Deprecated('Use brandBlue instead. New brand palette.')
  static const Color cargoPrimary = Color(0xFF10B981);
  @Deprecated('Use brandDarkBlue instead. New brand palette.')
  static const Color cargoDark = Color(0xFF059669);
  @Deprecated('Use brandLightBlue instead. New brand palette.')
  static const Color cargoLight = Color(0xFFD1FAE5);

  // Legacy Taxi Colors (DEPRECATED)
  @Deprecated('Use brandBlue instead. New brand palette.')
  static const Color taxiPrimary = Color(0xFF3B82F6);
  @Deprecated('Use brandDarkBlue instead. New brand palette.')
  static const Color taxiDark = Color(0xFF1D4ED8);
  @Deprecated('Use brandLightBlue instead. New brand palette.')
  static const Color taxiLight = Color(0xFFDBEAFE);

  // Extended Palette
  static const Color accent = Color(0xFFF6F35F); // Yellow accent
  static const Color secondary = Color(0xFF6366F1); // Keep for variety
  static const Color danger = Color(0xFFEF4444);
  static const Color dark = Color(0xFF1F2937);
  static const Color light = Color(0xFFF2F4F5); // Light gray (support)
  static const Color white = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFF374151);
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color info = Color(0xFF015E80); // Matches primary
  static const Color white70 = Colors.white70;

  // Gray Scale
  static const Color gray100 = Color(0xFFF2F4F5); // Light gray
  static const Color gray200 = Color(0xFFE5E7EB);
  static const Color gray300 = Color(0xFFD1D5DB);
  static const Color gray400 = Color(0xFF9CA3AF);
  static const Color gray500 = Color(0xFF6B7280);
  static const Color gray600 = Color(0xFF4B5563);
  static const Color gray700 = Color(0xFF374151);
  static const Color gray800 = Color(0xFF1F2937);
  static const Color gray900 = Color(0xFF111827);

  /// Get gradient for brand theme (Blue to Dark Blue)
  static List<Color> getGradient() => [brandBlue, brandDarkBlue];

  /// Get primary color for brand theme
  static Color getPrimary() => brandBlue;

  /// Get dark color for brand theme
  static Color getDark() => brandDarkBlue;

  /// Get light color for brand theme
  static Color getLight() => brandLightBlue;

  /// Get accent color (Yellow)
  static Color getAccent() => brandYellow;

  // DEPRECATED: Old methods (for backward compatibility)
  @Deprecated('Use getGradient() instead. New brand palette.')
  static List<Color> getGradientLegacy(bool isTaxi) =>
      isTaxi ? [taxiPrimary, taxiDark] : [cargoPrimary, cargoDark];

  @Deprecated('Use getPrimary() instead. New brand palette.')
  static Color getPrimaryLegacy(bool isTaxi) =>
      isTaxi ? taxiPrimary : cargoPrimary;

  @Deprecated('Use getDark() instead. New brand palette.')
  static Color getDarkLegacy(bool isTaxi) => isTaxi ? taxiDark : cargoDark;

  @Deprecated('Use getLight() instead. New brand palette.')
  static Color getLightLegacy(bool isTaxi) => isTaxi ? taxiLight : cargoLight;
}
