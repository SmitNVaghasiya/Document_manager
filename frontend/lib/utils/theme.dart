import 'package:material_ui/material_ui.dart';

/// Colour tokens: the light ones from the DocVault V3 design, and a dark set with the same roles.
/// Widgets read them with `context.colors`. Every text pair is checked in `test/looks_test.dart`.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.bg,
    required this.surface,
    required this.segment,
    required this.ink,
    required this.onInk,
    required this.onInkMuted,
    required this.muted,
    required this.muted2,
    required this.line,
    required this.handle,
    required this.dashed,
    required this.disabled,
    required this.accent,
    required this.warnBg,
    required this.danger,
    required this.dangerBg,
    required this.dangerBorder,
    required this.ok,
    required this.okBg,
    required this.strong,
    required this.onStrong,
    required this.onStrongMuted,
    required this.strongAction,
    required this.preview,
    required this.paper,
    required this.onPaper,
    required this.badge,
    required this.scrim,
    required this.avatars,
    required this.categories,
    required this.otherCategory,
  });

  /// Page, card and the selected part of a segmented control.
  final Color bg, surface, segment;

  /// Main text; also the fill of primary buttons and chosen chips, with [onInk] on it.
  final Color ink, onInk, onInkMuted;
  final Color muted, muted2, line, handle, dashed, disabled;
  final Color accent, warnBg, danger, dangerBg, dangerBorder, ok, okBg;

  /// Cards and bars that are dark in both themes (nav bar, vault card, snack bar).
  final Color strong, onStrong, onStrongMuted, strongAction;

  /// Behind a document preview, the page itself (white in both themes) and text on the page.
  final Color preview, paper, onPaper;
  final Color badge, scrim;

  /// Avatar colour pairs (background, foreground) offered on the profile screen.
  final List<(Color, Color)> avatars;

  /// Tinted (background, foreground) per built-in category.
  final Map<String, (Color, Color)> categories;
  final (Color, Color) otherCategory;

  (Color, Color) category(String name) => categories[name] ?? otherCategory;

  static const light = AppColors(
    bg: Color(0xFFF3F4F4),
    surface: Color(0xFFFFFFFF),
    segment: Color(0xFFFFFFFF),
    ink: Color(0xFF1E1F20),
    onInk: Color(0xFFFFFFFF),
    onInkMuted: Color(0xFFC9CBCD),
    muted: Color(0xFF5C5F62),
    muted2: Color(0xFF4A4D50),
    line: Color(0xFFE8E9EA),
    handle: Color(0xFFC4C7C9),
    dashed: Color(0xFF8A8D90),
    disabled: Color(0xFFD9DBDC),
    accent: Color(0xFFA84400),
    warnBg: Color(0xFFFFF1E6),
    danger: Color(0xFF9A3412),
    dangerBg: Color(0xFFFDE4D8),
    dangerBorder: Color(0xFFC2410C),
    ok: Color(0xFF136C33),
    okBg: Color(0xFFE8F1E8),
    strong: Color(0xFF1E1F20),
    onStrong: Color(0xFFFFFFFF),
    onStrongMuted: Color(0xFFC9CBCD),
    strongAction: Color(0xFFFFF1E6),
    preview: Color(0xFF2A2C2E),
    paper: Color(0xFFFFFFFF),
    onPaper: Color(0xFF5C5F62),
    badge: Color(0xFFFF8A3D),
    scrim: Color(0x8C1E1F20),
    avatars: [
      (Color(0xFFDCE8FF), Color(0xFF2B4C9B)),
      (Color(0xFFFDE8E8), Color(0xFFC81E1E)),
      (Color(0xFFE8F1E8), Color(0xFF136C33)),
      (Color(0xFFFFEBD2), Color(0xFFA34B07)),
    ],
    categories: {
      'Education': (Color(0xFFDCE8FF), Color(0xFF2B4C9B)),
      'Medical': (Color(0xFFFFE1DA), Color(0xFFA13A22)),
      'ID': (Color(0xFFFFF0C9), Color(0xFF7A4F00)),
      'Property': (Color(0xFFE2F1E4), Color(0xFF2F6B3A)),
      'Finance': (Color(0xFFEDE4FF), Color(0xFF5B3A9B)),
      'Vehicle': (Color(0xFFD9F2F0), Color(0xFF0F5F58)),
    },
    otherCategory: (Color(0xFFE8E9EA), Color(0xFF4A4D50)),
  );

  static const dark = AppColors(
    bg: Color(0xFF121314),
    surface: Color(0xFF1F2022),
    segment: Color(0xFF45484C),
    ink: Color(0xFFECEDEE),
    onInk: Color(0xFF1A1B1C),
    onInkMuted: Color(0xFF4A4D50),
    muted: Color(0xFFA9ACAF),
    muted2: Color(0xFFC2C5C8),
    line: Color(0xFF2E3033),
    handle: Color(0xFF4A4D50),
    dashed: Color(0xFF7A7D80),
    disabled: Color(0xFF35373A),
    accent: Color(0xFFFFA45C),
    warnBg: Color(0xFF3A2618),
    danger: Color(0xFFFF9B7A),
    dangerBg: Color(0xFF43211A),
    dangerBorder: Color(0xFFE0612F),
    ok: Color(0xFF6FD08C),
    okBg: Color(0xFF17301F),
    strong: Color(0xFF2C2E31),
    onStrong: Color(0xFFFFFFFF),
    onStrongMuted: Color(0xFFC9CBCD),
    strongAction: Color(0xFFFFB784),
    preview: Color(0xFF2A2C2E),
    paper: Color(0xFFFFFFFF),
    onPaper: Color(0xFF5C5F62),
    badge: Color(0xFFFF8A3D),
    scrim: Color(0x99000000),
    avatars: [
      (Color(0xFF1F2A47), Color(0xFFA8C1FF)),
      (Color(0xFF431F1F), Color(0xFFFFADAD)),
      (Color(0xFF17301F), Color(0xFF8FDBA4)),
      (Color(0xFF3F2A12), Color(0xFFFFC180)),
    ],
    categories: {
      'Education': (Color(0xFF1F2A47), Color(0xFFA8C1FF)),
      'Medical': (Color(0xFF45211A), Color(0xFFFFB4A2)),
      'ID': (Color(0xFF3D2F0B), Color(0xFFF2CB6B)),
      'Property': (Color(0xFF1B3322), Color(0xFF9BD6A5)),
      'Finance': (Color(0xFF2D2347), Color(0xFFC9B1FF)),
      'Vehicle': (Color(0xFF11332F), Color(0xFF8EDBD3)),
    },
    otherCategory: (Color(0xFF2E3033), Color(0xFFC2C5C8)),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) => other == null || t < 0.5 ? this : other;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

const profilePaletteNames = ['Blue', 'Red', 'Green', 'Orange'];

abstract final class AppTheme {
  static const font = 'PlusJakartaSans';

  static ThemeData get light => _build(AppColors.light, Brightness.light);
  static ThemeData get dark => _build(AppColors.dark, Brightness.dark);

  static ThemeData _build(AppColors c, Brightness brightness) {
    final scheme = ColorScheme.fromSeed(seedColor: AppColors.light.ink, brightness: brightness).copyWith(
      primary: c.ink,
      onPrimary: c.onInk,
      surface: c.bg,
      onSurface: c.ink,
      error: c.danger,
    );
    const radius20 = BorderRadius.all(Radius.circular(20));
    const radius16 = BorderRadius.all(Radius.circular(16));
    const noBorder = OutlineInputBorder(borderRadius: radius16, borderSide: BorderSide.none);
    return ThemeData(
      useMaterial3: true,
      fontFamily: font,
      colorScheme: scheme,
      extensions: [c],
      scaffoldBackgroundColor: c.bg,
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(
        headlineMedium: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.5, color: c.ink),
        headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4, color: c.ink),
        titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.ink),
        titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink),
        titleSmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
        bodyLarge: TextStyle(fontSize: 16, color: c.ink),
        bodyMedium: TextStyle(fontSize: 14, color: c.ink),
        bodySmall: TextStyle(fontSize: 13, color: c.muted),
        labelLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      iconTheme: IconThemeData(color: c.ink),
      appBarTheme: AppBarTheme(backgroundColor: c.bg, foregroundColor: c.ink, elevation: 0, scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        hintStyle: TextStyle(color: c.muted),
        border: noBorder,
        enabledBorder: noBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: radius16,
          borderSide: BorderSide(color: c.ink, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.bg,
        barrierColor: c.scrim,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(28))),
        titleTextStyle: TextStyle(fontFamily: font, fontSize: 20, fontWeight: FontWeight.w700, color: c.ink),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.bg,
        modalBackgroundColor: c.bg,
        modalBarrierColor: c.scrim,
        dragHandleColor: c.handle,
        dragHandleSize: const Size(44, 5),
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(30))),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onInk : (brightness == Brightness.light ? c.surface : c.ink),
        ),
        // An (empty) icon keeps the thumb full size in both states, as in the design.
        thumbIcon: const WidgetStatePropertyAll(Icon(null)),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.disabled) ? c.disabled : (s.contains(WidgetState.selected) ? c.ink : c.handle),
        ),
      ),
      chipTheme: const ChipThemeData(
        side: BorderSide.none,
        shape: StadiumBorder(),
        showCheckmark: false,
        labelPadding: EdgeInsets.symmetric(horizontal: 6),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.strong,
        contentTextStyle: TextStyle(fontFamily: font, color: c.onStrong, fontSize: 14),
        actionTextColor: c.strongAction,
        shape: const RoundedRectangleBorder(borderRadius: radius20),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.ink,
          textStyle: const TextStyle(fontFamily: font, fontWeight: FontWeight.w600, fontSize: 15),
          minimumSize: const Size(48, 48),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: c.bg,
        headerBackgroundColor: c.strong,
        headerForegroundColor: c.onStrong,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: c.ink),
    );
  }
}
