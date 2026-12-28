import 'package:material_ui/material_ui.dart';

/// Colour tokens taken from the DocVault V3 design.
abstract final class AppColors {
  static const bg = Color(0xFFF3F4F4);
  static const surface = Color(0xFFFFFFFF);
  static const ink = Color(0xFF1E1F20);
  static const muted = Color(0xFF5C5F62);
  static const muted2 = Color(0xFF4A4D50);
  static const onDarkMuted = Color(0xFFC9CBCD);
  static const line = Color(0xFFE8E9EA);
  static const handle = Color(0xFFC4C7C9);
  static const dashed = Color(0xFF8A8D90);
  static const disabled = Color(0xFFD9DBDC);
  static const accent = Color(0xFFA84400);
  static const warnBg = Color(0xFFFFF1E6);
  static const danger = Color(0xFF9A3412);
  static const dangerBg = Color(0xFFFDE4D8);
  static const dangerBorder = Color(0xFFC2410C);
  static const preview = Color(0xFF2A2C2E);
  static const scrim = Color(0x8C1E1F20);
  static const sheetBehind = Color(0xFF8E9193);
  static const okBg = Color(0xFFE8F1E8);
  static const ok = Color(0xFF15803D);
}

/// Avatar colour pairs (background, foreground) offered on the profile screen.
const profilePalette = <(Color, Color)>[
  (Color(0xFFDCE8FF), Color(0xFF2B4C9B)),
  (Color(0xFFFDE8E8), Color(0xFFC81E1E)),
  (Color(0xFFE8F1E8), Color(0xFF15803D)),
  (Color(0xFFFFEBD2), Color(0xFFB45309)),
];
const profilePaletteNames = ['Blue', 'Red', 'Green', 'Orange'];

abstract final class AppTheme {
  static const font = 'PlusJakartaSans';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.ink, brightness: Brightness.light).copyWith(
      primary: AppColors.ink,
      onPrimary: Colors.white,
      surface: AppColors.bg,
      onSurface: AppColors.ink,
      error: AppColors.danger,
    );
    const radius20 = BorderRadius.all(Radius.circular(20));
    return ThemeData(
      useMaterial3: true,
      fontFamily: font,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      splashFactory: InkSparkle.splashFactory,
      textTheme: const TextTheme(
        headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: AppColors.ink),
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: AppColors.ink),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink),
        titleSmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.ink),
        bodyLarge: TextStyle(fontSize: 16, color: AppColors.ink),
        bodyMedium: TextStyle(fontSize: 14, color: AppColors.ink),
        bodySmall: TextStyle(fontSize: 13, color: AppColors.muted),
        labelLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: AppColors.muted),
        border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16)), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: AppColors.ink, width: 1.5),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.bg,
        barrierColor: AppColors.scrim,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(28))),
        titleTextStyle: TextStyle(fontFamily: font, fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.ink),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.bg,
        modalBackgroundColor: AppColors.bg,
        modalBarrierColor: AppColors.scrim,
        dragHandleColor: AppColors.handle,
        dragHandleSize: Size(44, 5),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        // An (empty) icon keeps the thumb full size in both states, as in the design.
        thumbIcon: const WidgetStatePropertyAll(Icon(null)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled)
              ? AppColors.disabled
              : (s.contains(WidgetState.selected) ? AppColors.ink : AppColors.handle),
        ),
      ),
      chipTheme: const ChipThemeData(
        side: BorderSide.none,
        shape: StadiumBorder(),
        showCheckmark: false,
        labelPadding: EdgeInsets.symmetric(horizontal: 6),
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink,
        contentTextStyle: TextStyle(fontFamily: font, color: Colors.white, fontSize: 14),
        actionTextColor: AppColors.warnBg,
        shape: RoundedRectangleBorder(borderRadius: radius20),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          textStyle: const TextStyle(fontFamily: font, fontWeight: FontWeight.w600, fontSize: 15),
          minimumSize: const Size(48, 48),
        ),
      ),
      datePickerTheme: const DatePickerThemeData(
        backgroundColor: AppColors.bg,
        headerBackgroundColor: AppColors.ink,
        headerForegroundColor: Colors.white,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.ink),
    );
  }
}
