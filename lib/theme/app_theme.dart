import 'package:flutter/material.dart';
import '../widgets/fintech_ui.dart';

/// Ortoni Wallet Material 3 theme — Ultra-Minimal Editorial system:
/// - Light Canvas: Warm Alabaster Paper (#F6F4EE) with Pure Paper (#FFFFFF) cards & Charcoal Ink (#14181F)
/// - Dark Canvas: Obsidian Ink (#0B0D11) with Graphite (#13161C) cards & Warm Off-White (#F2F0EA)
/// - Precision Accents: Brand Emerald (#0E3B36) / Mint Teal (#5EEAD4) & Amber Gold (#C88212 / #F5B942)
class AppTheme {
  AppTheme._();

  static const Color logoNavy = Color(0xFF0E3B36);
  static const Color logoMintTeal = Color(0xFF5EEAD4);
  static const Color logoGold = Color(0xFFF5B942);
  static const Color logoIvory = Color(0xFFF6F4EE);
  static const Color inkDark = Color(0xFF14181F);
  static const Color inkSlate = Color(0xFF5E6572);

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
            primaryContainer: const Color(0xFF192428),
            onPrimaryContainer: const Color(0xFFCCFBF1),
            secondary: logoGold,
            onSecondary: const Color(0xFF2B1B00),
            secondaryContainer: const Color(0xFF2B2212),
            onSecondaryContainer: const Color(0xFFFDE68A),
            surface: const Color(0xFF13161C),
            onSurface: const Color(0xFFF2F0EA),
            onSurfaceVariant: const Color(0xFF949BA8),
            surfaceContainerHighest: const Color(0xFF1B1F27),
            outlineVariant: const Color(0xFF272C37),
          )
        : baseScheme.copyWith(
            primary: logoNavy,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFE6ECEA),
            onPrimaryContainer: logoNavy,
            secondary: const Color(0xFFC88212),
            onSecondary: Colors.white,
            secondaryContainer: const Color(0xFFFBF2DF),
            onSecondaryContainer: const Color(0xFF451A03),
            surface: Colors.white,
            onSurface: inkDark,
            onSurfaceVariant: inkSlate,
            surfaceContainerHighest: const Color(0xFFECE9E0),
            outlineVariant: const Color(0xFFDCD7CA),
          );

    final scaffoldBg = isDark ? const Color(0xFF0B0D11) : logoIvory;
    final cardBg = isDark ? const Color(0xFF13161C) : Colors.white;
    final inputBg = isDark ? const Color(0xFF191D25) : const Color(0xFFF9F8F4);

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: scaffoldBg,
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withValues(alpha: isDark ? 0.5 : 0.65),
        thickness: 0.8,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: scaffoldBg,
        foregroundColor: colorScheme.onSurface,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 19,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: cardBg,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.cardRadius),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(
              alpha: isDark ? 0.55 : 0.72,
            ),
            width: 0.9,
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
            color: colorScheme.outlineVariant.withValues(alpha: 0.75),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          borderSide: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          elevation: 0,
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.9),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.pillRadius),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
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
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    );
  }
}
