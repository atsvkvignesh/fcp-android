import 'package:material_ui/material_ui.dart';

/// Colours and sizes: a plain corporate look — navy side bar, white cards, one blue accent.
class Fcp {
  static const navy = Color(0xFF0F1B2D);
  static const navyHover = Color(0xFF1A2A42);
  static const navyActive = Color(0xFF213654);
  static const navyText = Color(0xFFB4C0D3);
  static const navyMuted = Color(0xFF7D8AA0);

  static const primary = Color(0xFF1D5FD1);
  static const primarySoft = Color(0xFFE8F0FD);
  static const bg = Color(0xFFF4F6F9);
  static const line = Color(0xFFE3E7ED);
  static const field = Color(0xFFD3D9E1);
  static const text = Color(0xFF111827);
  static const muted = Color(0xFF6B7280);
  static const faint = Color(0xFF9CA3AF);
  static const head = Color(0xFFF8FAFC);

  static const good = Color(0xFF15803D);
  static const goodSoft = Color(0xFFE7F6EC);
  static const warn = Color(0xFFB45309);
  static const warnSoft = Color(0xFFFEF3E2);
  static const bad = Color(0xFFC62828);
  static const badSoft = Color(0xFFFDECEC);
  static const info = Color(0xFF1D5FD1);
  static const infoSoft = Color(0xFFE8F0FD);

  /// Coir fibre amber: the brand mark only.
  static const brand = Color(0xFFE2A93B);

  // chart series
  static const belt = Color(0xFF1D5FD1);
  static const block = Color(0xFF0E9F6E);
  static const yard = Color(0xFF8B5CF6);
  static const series = [
    Color(0xFF1D5FD1),
    Color(0xFF0E9F6E),
    Color(0xFF8B5CF6),
    Color(0xFFEA580C),
    Color(0xFF0891B2),
    Color(0xFFDB2777),
    Color(0xFF65A30D),
    Color(0xFF7C3AED),
  ];

  static const radius = 10.0;
}

ThemeData fcpTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Fcp.primary).copyWith(
    primary: Fcp.primary,
    onPrimary: Colors.white,
    surface: Colors.white,
    onSurface: Fcp.text,
    onSurfaceVariant: Fcp.muted,
    error: Fcp.bad,
    outline: Fcp.field,
    outlineVariant: Fcp.line,
    surfaceContainerLowest: Colors.white,
    surfaceContainerLow: Fcp.head,
    surfaceContainer: Colors.white,
    surfaceContainerHigh: Colors.white,
    surfaceContainerHighest: Fcp.bg,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: const BorderSide(color: Fcp.field),
  );
  const shape8 = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Fcp.bg,
    dividerColor: Fcp.line,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarThemeData(
      backgroundColor: Colors.white,
      foregroundColor: Fcp.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Fcp.text, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: Colors.white,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Fcp.radius),
        side: const BorderSide(color: Fcp.line),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: const BorderSide(color: Fcp.primary, width: 1.6)),
      errorBorder: border.copyWith(borderSide: const BorderSide(color: Fcp.bad)),
      labelStyle: const TextStyle(color: Fcp.muted),
      hintStyle: const TextStyle(color: Fcp.faint),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Fcp.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: shape8,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Fcp.text,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: const BorderSide(color: Fcp.field),
        shape: shape8,
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Fcp.primary, shape: shape8),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: Fcp.primary,
      unselectedLabelColor: Fcp.muted,
      indicatorColor: Fcp.primary,
      dividerColor: Fcp.line,
      labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      tabAlignment: TabAlignment.start,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: const DividerThemeData(color: Fcp.line, thickness: 1, space: 1),
    popupMenuTheme: const PopupMenuThemeData(color: Colors.white, surfaceTintColor: Colors.transparent),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: Fcp.primarySoft,
        selectedForegroundColor: Fcp.primary,
        side: const BorderSide(color: Fcp.field),
        shape: shape8,
      ),
    ),
  );
}
