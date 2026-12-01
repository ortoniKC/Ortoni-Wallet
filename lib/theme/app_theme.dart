import 'package:flutter/material.dart';
import '../widgets/fintech_ui.dart';

/// Ortoni Wallet Material 3 theme aligned to the Money Plant Leaf + Navy logo:
/// - Primary: Midnight Navy (#0F172A) in light mode, Mint Teal (#5EEAD4) in dark mode
/// - Secondary: Warm Gold (#D99316 / #F5B942)
/// - Surface / Ivory: Warm Ivory (#F4F1EA) in light mode, Midnight Slate (#090E1A) in dark mode
class AppTheme {
  AppTheme._();

  static const Color logoNavy = Color(0xFF0E3B36);
  static const Color logoMintTeal = Color(0xFF5EEAD4);
  static const Color logoGold = Color(0xFFF5B942);
  static const Color logoIvory = Color(0xFFF4F1EA);

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: logoNavy,
      secondary: logoGold,
      brightness: brightness,
    );

    final colorScheme = isDark
        ? baseScheme.copyWith(
            primary: logoMintTeal,
            onPrimary: const Color(0xFF062420),
            primaryContainer: const Color(0xFF1E293B),
            onPrimaryContainer: const Color(0xFFCCFBF1),
            secondary: logoGold,
            onSecondary: const Color(0xFF2B1B00),
            secondaryContainer: const Color(0xFF3F2D0A),
            onSecondaryContainer: const Color(0xFFFDE68A),
          )
        : baseScheme.copyWith(
            primary: logoNavy,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFE2E8F0),
            onPrimaryContainer: logoNavy,
            secondary: const Color(0xFFD99316),
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFFEF3C7),
            onSecondaryContainer: const Color(0xFF451A03),
          );

    final scaffoldBg = isDark ? const Color(0xFF090E1A) : logoIvory;
    final cardBg = isDark ? const Color(0xFF111827) : Colors.white;
    final inputBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF9F7F2);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.cardRadius),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.25 : 0.42,
            ),
          ),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardBg,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTokens.sheetRadius),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputBg,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.45),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.8),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 70,
        elevation: 0,
        backgroundColor: cardBg,
        indicatorColor: colorScheme.primaryContainer,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
    );
  }
}
