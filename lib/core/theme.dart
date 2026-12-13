import 'package:flutter/material.dart';

/// Paper ledger color palette designed for high contrast (4.5:1+) in daylight.
class LedgerColors {
  LedgerColors._();

  static const Color paper = Color(0xFFFAF3E3);
  static const Color paperAlt = Color(0xFFF2E6CE);
  static const Color paperHeader = Color(0xFFEAD9BA);
  static const Color paperTotal = Color(0xFFE3CEA8);
  static const Color gridLine = Color(0xFFBBA37E);
  static const Color gridLineStrong = Color(0xFF6B4E35);

  static const Color ink = Color(0xFF2B1D12); // ~13:1 on paper
  static const Color inkMuted = Color(0xFF5A4331); // ~7.2:1 on paper
  static const Color terracotta = Color(0xFFA84420); // ~5.4:1 with white
  static const Color terracottaDark = Color(0xFF7D2F14);
  static const Color deliveredGreen = Color(0xFF1E6B3A);
  static const Color white = Color(0xFFFFFFFF);
}

ThemeData buildLedgerTheme() {
  const baseTextTheme = TextTheme(
    bodyLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      color: LedgerColors.ink,
      height: 1.25,
    ),
    bodyMedium: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      color: LedgerColors.ink,
      height: 1.25,
    ),
    titleLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 22,
      fontWeight: FontWeight.w700,
      color: LedgerColors.ink,
      height: 1.2,
    ),
    titleMedium: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: LedgerColors.ink,
      height: 1.2,
    ),
    labelLarge: TextStyle(
      fontFamily: 'NotoSansGujarati',
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: LedgerColors.white,
    ),
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: 'NotoSansGujarati',
    scaffoldBackgroundColor: LedgerColors.paper,
    colorScheme: const ColorScheme.light(
      primary: LedgerColors.terracotta,
      onPrimary: LedgerColors.white,
      secondary: LedgerColors.ink,
      onSecondary: LedgerColors.white,
      surface: LedgerColors.paper,
      onSurface: LedgerColors.ink,
      outline: LedgerColors.gridLineStrong,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: LedgerColors.ink,
      foregroundColor: LedgerColors.paper,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        fontFamily: 'NotoSansGujarati',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: LedgerColors.paper,
      ),
    ),
    textTheme: baseTextTheme,
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: LedgerColors.terracotta,
        foregroundColor: LedgerColors.white,
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'NotoSansGujarati',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: LedgerColors.ink,
        side: const BorderSide(color: LedgerColors.ink, width: 2),
        minimumSize: const Size(0, 56),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(
          fontFamily: 'NotoSansGujarati',
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    dividerColor: LedgerColors.gridLine,
  );
}
