// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class AppTheme {
  // Private constructor
  AppTheme._();

  /// Single theme for Brand Blue & Yellow system
  static ThemeData getTheme() {
    // Use brand blue colors as primary
    final Color primaryColor = AppColors.brandBlue;
    final Color darkColor = AppColors.brandDarkBlue;
    final Color lightColor = AppColors.brandLightBlue;
    final Color accentColor = AppColors.brandYellow;

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,

      // Color Scheme - Brand Blue & Yellow
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryColor,
        primary: primaryColor,
        onPrimary: AppColors.white,
        secondary: accentColor, // Yellow as secondary
        onSecondary: AppColors.dark, // Dark text on yellow
        surface: AppColors.white,
        error: AppColors.danger,
        onSurface: AppColors.dark,
        surfaceTint: primaryColor,
      ),

      // Typography
      textTheme: GoogleFonts.interTextTheme().copyWith(
        // Headlines use primary blue
        headlineLarge: GoogleFonts.inter(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
        headlineMedium: GoogleFonts.inter(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: primaryColor,
        ),
        headlineSmall: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: primaryColor,
        ),
        // Body text uses dark gray
        bodyLarge: GoogleFonts.inter(
          fontSize: 16,
          color: AppColors.dark,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 14,
          color: AppColors.dark,
        ),
        // Labels can use accent yellow for highlights
        labelLarge: GoogleFonts.inter(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: accentColor,
        ),
      ),

      // Backgrounds
      scaffoldBackgroundColor: AppColors.light, // Light gray background

      // AppBar Configuration - Blue background with white text
      appBarTheme: AppBarTheme(
        elevation: 0,
        centerTitle: true,
        backgroundColor: primaryColor,
        foregroundColor: AppColors.white,
        iconTheme: const IconThemeData(color: AppColors.white),
        titleTextStyle: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColors.white,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),

      // Card Theme - White cards with subtle borders
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0.5,
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.dark.withOpacity(0.05)),
        ),
      ),

      // Input Decoration (TextFields)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.dark.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.dark.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primaryColor, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        // Yellow accent for focused labels
        labelStyle: TextStyle(color: AppColors.gray500),
        floatingLabelStyle: TextStyle(color: primaryColor),
      ),

      // Bottom Navigation Bar - White with blue selected
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.white,
        selectedItemColor: primaryColor,
        unselectedItemColor: AppColors.surface.withOpacity(0.6),
        type: BottomNavigationBarType.fixed,
        elevation: 20,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),

      // Elevated Button Theme - Blue background
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryColor,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.surface.withOpacity(0.12),
          disabledForegroundColor: AppColors.surface.withOpacity(0.38),
          elevation: 0,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),

      // Outlined Button Theme - Blue border
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          minimumSize: const Size(double.infinity, 54),
          side: BorderSide(color: primaryColor, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 16,
          ),
        ),
      ),

      // Text Button Theme - Blue text
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryColor,
          textStyle: GoogleFonts.inter(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),

      // Chip Theme - Light blue background with blue text
      chipTheme: ChipThemeData(
        backgroundColor: lightColor,
        labelStyle: TextStyle(color: primaryColor, fontWeight: FontWeight.w500),
        side: BorderSide.none,
        shape: const StadiumBorder(),
        selectedColor: accentColor, // Yellow when selected
        checkmarkColor: AppColors.dark,
      ),

      // Floating Action Button Theme - Yellow accent
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: accentColor,
        foregroundColor: AppColors.dark, // Dark icon on yellow
        elevation: 4,
      ),

      // Divider Theme
      dividerTheme: DividerThemeData(
        color: AppColors.dark.withOpacity(0.1),
        thickness: 1,
      ),

      // List Tile Theme
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        iconColor: primaryColor,
        textColor: AppColors.dark,
      ),

      // Switch Theme - Blue active, yellow thumb
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return accentColor;
          }
          return AppColors.gray400;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryColor.withOpacity(0.5);
          }
          return AppColors.gray200;
        }),
      ),

      // Checkbox Theme - Blue check
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryColor;
          }
          return Colors.transparent; // FIXED: Use Colors.transparent
        }),
        checkColor: WidgetStateProperty.all(AppColors.white),
        side: BorderSide(color: AppColors.gray400),
      ),

      // Radio Theme - Blue selected
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return primaryColor;
          }
          return AppColors.gray400;
        }),
      ),

      // Slider Theme - Blue track, yellow thumb
      sliderTheme: SliderThemeData(
        activeTrackColor: primaryColor,
        inactiveTrackColor: lightColor,
        thumbColor: accentColor,
        overlayColor: primaryColor.withOpacity(0.2),
      ),

      // Progress Indicator Theme - Blue
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: primaryColor,
        circularTrackColor: lightColor,
        linearTrackColor: lightColor,
      ),

      // Tab Bar Theme - Blue indicator (FIXED: Use TabBarThemeData)
      tabBarTheme: TabBarThemeData(
        labelColor: primaryColor,
        unselectedLabelColor: AppColors.gray500,
        indicatorColor: primaryColor,
        labelStyle: GoogleFonts.inter(fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.inter(fontWeight: FontWeight.w500),
      ),

      // Dialog Theme (FIXED: Use DialogThemeData)
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        titleTextStyle: GoogleFonts.inter(
          fontSize: 20,
          fontWeight: FontWeight.w600,
          color: primaryColor,
        ),
      ),

      // Snack Bar Theme - Dark with yellow accent option
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.dark,
        contentTextStyle: GoogleFonts.inter(color: AppColors.white),
        actionTextColor: accentColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        behavior: SnackBarBehavior.floating,
      ),

      // Tooltip Theme
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: AppColors.dark,
          borderRadius: BorderRadius.circular(8),
        ),
        textStyle: GoogleFonts.inter(color: AppColors.white, fontSize: 12),
      ),
    );
  }

  /// Light theme - brand blue & yellow
  static ThemeData get lightTheme => getTheme();

  /// Dark theme placeholder (uses same colors for now)
  static ThemeData get darkTheme => getTheme();
}
