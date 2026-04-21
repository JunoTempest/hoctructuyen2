// lib/app/theme/app_theme.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

abstract class AppColors {
  static const primary        = Color(0xFF3B82F6);
  static const primaryLight   = Color(0xFF60A5FA);
  static const primaryDark    = Color(0xFF2563EB);
  static const secondary      = Color(0xFF8B5CF6);
  static const success        = Color(0xFF22C55E);
  static const warning        = Color(0xFFF59E0B);
  static const error          = Color(0xFFEF4444);
  static const info           = Color(0xFF06B6D4);

  // Light
  static const bg             = Color(0xFFF8FAFC);
  static const surface        = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF1F5F9);
  static const border         = Color(0xFFE2E8F0);
  static const divider        = Color(0xFFF1F5F9);

  // Dark — thật sự đen
  static const darkBg             = Color(0xFF000000);   // pure black
  static const darkSurface        = Color(0xFF0D0D0D);   // gần đen
  static const darkSurfaceVariant = Color(0xFF1A1A1A);   // card/input
  static const darkBorder         = Color(0xFF2A2A2A);   // border tinh tế
  static const darkElevated       = Color(0xFF141414);   // bottom sheet, dialog

  // Text
  static const textPrimary    = Color(0xFF0F172A);
  static const textSecondary  = Color(0xFF475569);
  static const textSub        = Color(0xFF94A3B8);
  static const textDisabled   = Color(0xFFCBD5E1);

  // Role
  static const teacherColor   = Color(0xFF06B6D4);
  static const studentColor   = Color(0xFF22C55E);
  static const adminColor     = Color(0xFF8B5CF6);
}

abstract class AppTheme {
  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark  => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final bg         = isDark ? AppColors.darkBg             : AppColors.bg;
    final surface    = isDark ? AppColors.darkSurface        : AppColors.surface;
    final surfaceVar = isDark ? AppColors.darkSurfaceVariant : AppColors.surfaceVariant;
    final borderC    = isDark ? AppColors.darkBorder         : AppColors.border;
    final elevated   = isDark ? AppColors.darkElevated       : AppColors.surface;
    final textC      = isDark ? const Color(0xFFEEEEEE)      : AppColors.textPrimary;
    final textSubC   = isDark ? const Color(0xFF6B7280)      : AppColors.textSub;

    final cs = ColorScheme.fromSeed(
      seedColor:  AppColors.primary,
      brightness: brightness,
      primary:    AppColors.primary,
      secondary:  AppColors.secondary,
      error:      AppColors.error,
      surface:    surface,
      onSurface:  textC,
    ).copyWith(
      surfaceContainerHighest: surfaceVar,
      outline: borderC,
      // dark mode: đảm bảo tất cả container đều đen
      surfaceContainer: isDark ? AppColors.darkSurfaceVariant : null,
      surfaceContainerLow: isDark ? AppColors.darkSurface : null,
      surfaceContainerHigh: isDark ? AppColors.darkElevated : null,
      surfaceDim: isDark ? AppColors.darkBg : null,
      surfaceBright: isDark ? AppColors.darkSurfaceVariant : null,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness:   brightness,
      colorScheme:  cs,
      scaffoldBackgroundColor: bg,
    );

    return base.copyWith(
      textTheme: GoogleFonts.interTextTheme(base.textTheme)
          .apply(bodyColor: textC, displayColor: textC),

      appBarTheme: AppBarTheme(
        elevation: 0, centerTitle: false,
        backgroundColor: surface,
        foregroundColor: textC,
        surfaceTintColor: Colors.transparent,
        shadowColor: isDark ? Colors.black : Colors.transparent,
        titleTextStyle: GoogleFonts.inter(
            fontSize: 18, fontWeight: FontWeight.w700, color: textC),
        iconTheme: IconThemeData(color: textC),
      ),

      cardTheme: CardThemeData(
        elevation: 0,
        color: surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: borderC, width: 1),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          minimumSize: const Size(double.infinity, 50),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.primary),
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceVar,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle:  TextStyle(color: textSubC),
        labelStyle: TextStyle(color: textSubC),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderC)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.primary, width: 1.5)),
        errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.error)),
        disabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderC.withValues(alpha: 0.5))),
      ),

      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.12),
        labelTextStyle: WidgetStateProperty.resolveWith((s) {
          final sel = s.contains(WidgetState.selected);
          return GoogleFonts.inter(
            fontSize: 11,
            fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
            color: sel ? AppColors.primary : textSubC,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
          color: s.contains(WidgetState.selected) ? AppColors.primary : textSubC,
          size: 22,
        )),
      ),

      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: elevated,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: elevated,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      ),

      dialogTheme: DialogThemeData(
        backgroundColor: elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        titleTextStyle: GoogleFonts.inter(
            fontSize: 17, fontWeight: FontWeight.w700, color: textC),
        contentTextStyle: GoogleFonts.inter(fontSize: 14, color: textSubC),
      ),

      drawerTheme: DrawerThemeData(
        backgroundColor: elevated,
        surfaceTintColor: Colors.transparent,
      ),

      popupMenuTheme: PopupMenuThemeData(
        color: elevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),

      dividerTheme: DividerThemeData(color: borderC, thickness: 1, space: 1),

      listTileTheme: ListTileThemeData(
        tileColor: Colors.transparent,
        textColor: textC,
        iconColor: textSubC,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 2,
      ),

      chipTheme: ChipThemeData(
        backgroundColor: surfaceVar,
        labelStyle: TextStyle(color: textC, fontSize: 12),
        side: BorderSide(color: borderC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),

      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.selected) ? Colors.white : textSubC),
        trackColor: WidgetStateProperty.resolveWith((s) =>
        s.contains(WidgetState.selected) ? AppColors.primary : borderC),
      ),

      tabBarTheme: TabBarThemeData(
        labelColor: AppColors.primary,
        unselectedLabelColor: textSubC,
        indicatorColor: AppColors.primary,
        indicatorSize: TabBarIndicatorSize.label,
        labelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle: GoogleFonts.inter(fontSize: 13, fontWeight: FontWeight.w500),
      ),

      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? const Color(0xFF1A1A1A) : const Color(0xFF1E293B),
        contentTextStyle: GoogleFonts.inter(color: Colors.white, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}