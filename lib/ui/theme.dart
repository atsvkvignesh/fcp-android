import 'package:material_ui/material_ui.dart';

/// Colours and sizes: a plain corporate look — navy side bar, cards, one blue accent.
/// Light and dark sets; [dark] is switched by the app (system setting or the person's choice).
class Fcp {
  static bool dark = false;

  static Color _p(int light, int night) => Color(dark ? night : light);

  static Color get navy => _p(0xFF0F1B2D, 0xFF0A1220);
  static Color get navyHover => _p(0xFF1A2A42, 0xFF152036);
  static Color get navyActive => _p(0xFF213654, 0xFF1C2B45);
  static Color get navyText => _p(0xFFB4C0D3, 0xFFAEB9CC);
  static Color get navyMuted => _p(0xFF7D8AA0, 0xFF6F7C92);

  static Color get primary => _p(0xFF1D5FD1, 0xFF5B95F5);
  static Color get primarySoft => _p(0xFFE8F0FD, 0xFF1B2B48);
  static Color get bg => _p(0xFFF4F6F9, 0xFF0E1522);
  static Color get surface => _p(0xFFFFFFFF, 0xFF161F2E);
  static Color get line => _p(0xFFE3E7ED, 0xFF253043);
  static Color get field => _p(0xFFD3D9E1, 0xFF34425A);
  static Color get text => _p(0xFF111827, 0xFFE6E9EF);
  static Color get muted => _p(0xFF6B7280, 0xFF9AA4B5);
  static Color get faint => _p(0xFF9CA3AF, 0xFF677388);
  static Color get head => _p(0xFFF8FAFC, 0xFF1A2434);

  static Color get good => _p(0xFF15803D, 0xFF4ADE80);
  static Color get goodSoft => _p(0xFFE7F6EC, 0xFF13301F);
  static Color get warn => _p(0xFFB45309, 0xFFF5A524);
  static Color get warnSoft => _p(0xFFFEF3E2, 0xFF35260C);
  static Color get bad => _p(0xFFC62828, 0xFFF87171);
  static Color get badSoft => _p(0xFFFDECEC, 0xFF3B1818);
  static Color get info => primary;
  static Color get infoSoft => primarySoft;

  /// Coir fibre amber: the brand mark only.
  static const brand = Color(0xFFE2A93B);

  // chart series
  static Color get belt => _p(0xFF1D5FD1, 0xFF5B95F5);
  static Color get block => _p(0xFF0E9F6E, 0xFF34D399);
  static Color get yard => _p(0xFF8B5CF6, 0xFFA78BFA);
  static List<Color> get series => dark
      ? const [
          Color(0xFF5B95F5),
          Color(0xFF34D399),
          Color(0xFFA78BFA),
          Color(0xFFFB923C),
          Color(0xFF22D3EE),
          Color(0xFFF472B6),
          Color(0xFFA3E635),
          Color(0xFFC4B5FD),
        ]
      : const [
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
  final scheme = ColorScheme.fromSeed(seedColor: Fcp.primary, brightness: Fcp.dark ? Brightness.dark : Brightness.light).copyWith(
    primary: Fcp.primary,
    onPrimary: Colors.white,
    surface: Fcp.surface,
    onSurface: Fcp.text,
    onSurfaceVariant: Fcp.muted,
    error: Fcp.bad,
    outline: Fcp.field,
    outlineVariant: Fcp.line,
    surfaceContainerLowest: Fcp.surface,
    surfaceContainerLow: Fcp.head,
    surfaceContainer: Fcp.surface,
    surfaceContainerHigh: Fcp.surface,
    surfaceContainerHighest: Fcp.bg,
  );
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: Fcp.field),
  );
  const shape8 = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8)));
  return ThemeData(
    useMaterial3: true,
    brightness: Fcp.dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: Fcp.bg,
    dividerColor: Fcp.line,
    visualDensity: VisualDensity.standard,
    appBarTheme: AppBarThemeData(
      backgroundColor: Fcp.surface,
      foregroundColor: Fcp.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(color: Fcp.text, fontSize: 18, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      color: Fcp.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Fcp.radius),
        side: BorderSide(color: Fcp.line),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      isDense: true,
      filled: true,
      fillColor: Fcp.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(borderSide: BorderSide(color: Fcp.primary, width: 1.6)),
      errorBorder: border.copyWith(borderSide: BorderSide(color: Fcp.bad)),
      labelStyle: TextStyle(color: Fcp.muted),
      hintStyle: TextStyle(color: Fcp.faint),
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
        side: BorderSide(color: Fcp.field),
        shape: shape8,
        textStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Fcp.primary, shape: shape8),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Fcp.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    tabBarTheme: TabBarThemeData(
      labelColor: Fcp.primary,
      unselectedLabelColor: Fcp.muted,
      indicatorColor: Fcp.primary,
      dividerColor: Fcp.line,
      labelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
      tabAlignment: TabAlignment.start,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: DividerThemeData(color: Fcp.line, thickness: 1, space: 1),
    popupMenuTheme: PopupMenuThemeData(color: Fcp.surface, surfaceTintColor: Colors.transparent),
    drawerTheme: DrawerThemeData(backgroundColor: Fcp.navy),
    dropdownMenuTheme: DropdownMenuThemeData(menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(Fcp.surface))),
    datePickerTheme: DatePickerThemeData(backgroundColor: Fcp.surface, surfaceTintColor: Colors.transparent),
    canvasColor: Fcp.surface,
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: Fcp.primarySoft,
        selectedForegroundColor: Fcp.primary,
        side: BorderSide(color: Fcp.field),
        shape: shape8,
      ),
    ),
  );
}
