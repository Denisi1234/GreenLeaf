import 'package:flutter/material.dart';

/// Immutable monochrome color palette backing Square POS Light and Dark modes.
@immutable
class SqPalette {
  const SqPalette({
    required this.id,
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.surfaceSubtle,
    required this.surfaceMuted,
    required this.controlFill,
    required this.pillFill,
    required this.hairline,
    required this.divider,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.primaryTint,
    required this.onPrimary,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.inkTertiary,
    required this.chevron,
    required this.disabledFill,
    required this.disabledInk,
    required this.accentBlue,
    required this.accentBlueTint,
    required this.positiveFg,
    required this.positiveBg,
    required this.negativeFg,
    required this.negativeBg,
    required this.destructiveFill,
    required this.warningFg,
    required this.warningBg,
    required this.warningDot,
    required this.dragHandle,
    required this.splash,
    required this.highlight,
    required this.selection,
    required this.switchInactiveThumb,
  });

  final String id;
  final bool isDark;

  final Color canvas;
  final Color surface;
  final Color surfaceSubtle;
  final Color surfaceMuted;
  final Color controlFill;
  final Color pillFill;

  final Color hairline;
  final Color divider;
  final Color border;
  final Color borderStrong;

  final Color primary;
  final Color primaryTint;
  final Color onPrimary;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color inkTertiary;
  final Color chevron;
  final Color disabledFill;
  final Color disabledInk;

  final Color accentBlue;
  final Color accentBlueTint;

  final Color positiveFg;
  final Color positiveBg;
  final Color negativeFg;
  final Color negativeBg;
  final Color destructiveFill;
  final Color warningFg;
  final Color warningBg;
  final Color warningDot;

  final Color dragHandle;
  final Color splash;
  final Color highlight;
  final Color selection;
  final Color switchInactiveThumb;

  Brightness get brightness => isDark ? Brightness.dark : Brightness.light;
}

/// Authentic 2025–2026 Square POS Mobile palettes: pure neutral Light & Dark.
/// Zero purple/blue/green tint on neutrals; seamless edge-to-edge surfaces.
class SqPalettes {
  SqPalettes._();

  /// Pure Square POS Light monochrome (default).
  static const SqPalette light = SqPalette(
    id: 'light',
    isDark: false,
    canvas: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceSubtle: Color(0xFFF6F6F6),
    surfaceMuted: Color(0xFFF2F2F2),
    controlFill: Color(0xFFF2F2F2),
    pillFill: Color(0xFFEFEFEF),
    hairline: Color(0xFFEFEFEF),
    divider: Color(0xFFE5E5E5),
    border: Color(0xFFE0E0E0),
    borderStrong: Color(0xFFCCCCCC),
    primary: Color(0xFF000000),
    primaryTint: Color(0xFFF2F2F2),
    onPrimary: Color(0xFFFFFFFF),
    ink: Color(0xFF111111),
    inkSecondary: Color(0xFF4A4A4A),
    inkMuted: Color(0xFF707070),
    inkTertiary: Color(0xFF999999),
    chevron: Color(0xFF999999),
    disabledFill: Color(0xFFE8E8E8),
    disabledInk: Color(0xFF9E9E9E),
    accentBlue: Color(0xFF006AFF),
    accentBlueTint: Color(0xFFEBF3FF),
    positiveFg: Color(0xFF137333),
    positiveBg: Color(0xFFE6F4EA),
    negativeFg: Color(0xFFD93025),
    negativeBg: Color(0xFFFCE8E6),
    destructiveFill: Color(0xFFD93025),
    warningFg: Color(0xFFB45309),
    warningBg: Color(0xFFFEF3C7),
    warningDot: Color(0xFFF59E0B),
    dragHandle: Color(0xFFD6D6D6),
    splash: Color(0x0D000000),
    highlight: Color(0x08000000),
    selection: Color(0x26000000),
    switchInactiveThumb: Color(0xFFFFFFFF),
  );

  /// Pure neutral Square POS Dark Mode (zero indigo/blue tint).
  /// `canvas` is pure #000000; elevated sheets/dialogs sit on #161616 `surface`.
  static const SqPalette dark = SqPalette(
    id: 'dark',
    isDark: true,
    canvas: Color(0xFF000000),
    surface: Color(0xFF161616),
    surfaceSubtle: Color(0xFF121212),
    surfaceMuted: Color(0xFF1C1C1C),
    controlFill: Color(0xFF1C1C1C),
    pillFill: Color(0xFF242424),
    hairline: Color(0xFF1F1F1F),
    divider: Color(0xFF262626),
    border: Color(0xFF2E2E2E),
    borderStrong: Color(0xFF454545),
    primary: Color(0xFFFFFFFF),
    primaryTint: Color(0xFF1F1F1F),
    onPrimary: Color(0xFF000000),
    ink: Color(0xFFF5F5F5),
    inkSecondary: Color(0xFFC2C2C2),
    inkMuted: Color(0xFF8E8E8E),
    inkTertiary: Color(0xFF666666),
    chevron: Color(0xFF707070),
    disabledFill: Color(0xFF222222),
    disabledInk: Color(0xFF666666),
    accentBlue: Color(0xFF4C95FF),
    accentBlueTint: Color(0xFF14253D),
    positiveFg: Color(0xFF4ADE80),
    positiveBg: Color(0xFF11291B),
    negativeFg: Color(0xFFF87171),
    negativeBg: Color(0xFF311517),
    destructiveFill: Color(0xFFDC2626),
    warningFg: Color(0xFFFBBF24),
    warningBg: Color(0xFF30220C),
    warningDot: Color(0xFFFBBF24),
    dragHandle: Color(0xFF4A4A4A),
    splash: Color(0x1AFFFFFF),
    highlight: Color(0x12FFFFFF),
    selection: Color(0x33FFFFFF),
    switchInactiveThumb: Color(0xFFD4D4D4),
  );

  /// Resolves any persisted theme preference cleanly to Light or Dark.
  static SqPalette resolve(String themeId, Brightness platformBrightness) {
    switch (themeId.trim().toLowerCase()) {
      case 'system':
        return platformBrightness == Brightness.dark ? dark : light;
      case 'dark':
      case 'oled':
      case 'graphite':
      case 'whatsapp_dark':
        return dark;
      case 'light':
      case 'warm':
      case 'slate':
      case 'emerald':
      default:
        return light;
    }
  }

  /// Normalizes persisted legacy theme keys into Square's 3 real modes.
  static String normalizeMode(String themeId) {
    switch (themeId.trim().toLowerCase()) {
      case 'system':
        return 'system';
      case 'dark':
      case 'oled':
      case 'graphite':
      case 'whatsapp_dark':
        return 'dark';
      case 'light':
      case 'warm':
      case 'slate':
      case 'emerald':
      default:
        return 'light';
    }
  }

  static String labelFor(String themeId, {required bool sw}) {
    switch (normalizeMode(themeId)) {
      case 'system':
        return sw ? 'Mfumo wa simu' : 'System';
      case 'dark':
        return sw ? 'Giza' : 'Dark';
      case 'light':
      default:
        return sw ? 'Mwanga' : 'Light';
    }
  }
}

/// Inherited scope broadcasting active [SqPalette] changes immediately across
/// every mounted route and reusable Square component.
class SqThemeScope extends InheritedWidget {
  const SqThemeScope({
    super.key,
    required this.palette,
    required super.child,
  });

  final SqPalette palette;

  static SqPalette watch(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SqThemeScope>();
    return scope?.palette ?? SqColors.active;
  }

  @override
  bool updateShouldNotify(SqThemeScope oldWidget) =>
      oldWidget.palette.id != palette.id ||
      oldWidget.palette.isDark != palette.isDark;
}

/// Pure 2025–2026 Square POS Mobile monochrome design tokens.
class SqColors {
  SqColors._();

  static SqPalette _active = SqPalettes.light;

  static SqPalette get active => _active;
  static bool get isDark => _active.isDark;

  static void setActivePalette(SqPalette palette) {
    _active = palette;
  }

  // Surfaces
  static Color get canvas => _active.canvas;
  static Color get surface => _active.surface;
  static Color get surfaceSubtle => _active.surfaceSubtle;
  static Color get surfaceMuted => _active.surfaceMuted;
  static Color get controlFill => _active.controlFill;
  static Color get pillFill => _active.pillFill;

  // Crisp 1px hairlines & borders
  static Color get hairline => _active.hairline;
  static Color get divider => _active.divider;
  static Color get border => _active.border;
  static Color get borderStrong => _active.borderStrong;

  // Primary action & pure ink hierarchy
  static Color get primary => _active.primary;
  static Color get primaryTint => _active.primaryTint;
  static Color get onPrimary => _active.onPrimary;
  static Color get ink => _active.ink;
  static Color get inkSecondary => _active.inkSecondary;
  static Color get inkMuted => _active.inkMuted;
  static Color get inkTertiary => _active.inkTertiary;
  static Color get chevron => _active.chevron;
  static Color get disabledFill => _active.disabledFill;
  static Color get disabledInk => _active.disabledInk;

  // Square signature action blue
  static Color get accentBlue => _active.accentBlue;
  static Color get accentBlueTint => _active.accentBlueTint;

  // Semantic status badges & destructive fills
  static Color get positiveFg => _active.positiveFg;
  static Color get positiveBg => _active.positiveBg;
  static Color get negativeFg => _active.negativeFg;
  static Color get negativeBg => _active.negativeBg;
  static Color get destructiveFill => _active.destructiveFill;
  static Color get warningFg => _active.warningFg;
  static Color get warningBg => _active.warningBg;
  static Color get warningDot => _active.warningDot;

  // Square product grid tile tones & customer avatar tones
  static const List<Color> tileTones = <Color>[
    Color(0xFF006AFF),
    Color(0xFF15803D),
    Color(0xFF0F766E),
    Color(0xFF2B2B2B),
    Color(0xFFC2590A),
    Color(0xFFC5221F),
    Color(0xFF4338CA),
    Color(0xFF6D28D9),
  ];

  static Color toneFor(String seed) =>
      tileTones[seed.trim().hashCode.abs() % tileTones.length];

  static String monogramFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    if (trimmed.length == 1) return trimmed.toUpperCase();
    return '${trimmed[0].toUpperCase()}${trimmed[1].toLowerCase()}';
  }
}

class SqRadius {
  SqRadius._();

  static const double sm = 6.0;
  static const double md = 8.0;
  static const double lg = 12.0;

  /// Authentic Square 2025–2026 full-pill CTA shape.
  static const OutlinedBorder actionShape = StadiumBorder();
  static const double sheet = 20.0;
  static const double pill = 9999.0;
}

class SqSpace {
  SqSpace._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
  static const double xxxl = 28.0;
}

/// Standardized Square POS Mobile component height & control size tokens.
class SqSize {
  SqSize._();

  static const double toolbarHeight = 54.0;
  static const double rowHeight = 56.0;
  static const double rowHeightCompact = 52.0;
  static const double buttonHeight = 52.0;
  static const double controlHeight = 46.0;
  static const double chipBarHeight = 44.0;
  static const double iconButton = 40.0;
}

/// Bundled offline typography with tabular numerals for monetary figures.
class SqText {
  SqText._();

  static const fontFamily = 'AzaRoboto';

  static const List<FontFeature> _tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle get displayAmount => TextStyle(
        fontFamily: fontFamily,
        fontSize: 44,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.3,
        height: 1.06,
        color: SqColors.ink,
        fontFeatures: _tabular,
      );

  static TextStyle get amountHero => displayAmount;

  static TextStyle get pageTitle => TextStyle(
        fontFamily: fontFamily,
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
        height: 1.18,
        color: SqColors.ink,
      );

  static TextStyle get modalTitle => TextStyle(
        fontFamily: fontFamily,
        fontSize: 16.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.25,
        color: SqColors.ink,
      );

  static TextStyle get kpiValue => TextStyle(
        fontFamily: fontFamily,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.45,
        height: 1.12,
        color: SqColors.ink,
        fontFeatures: _tabular,
      );

  static TextStyle get button => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.15,
        color: SqColors.onPrimary,
        fontFeatures: _tabular,
      );

  static TextStyle get rowTitle => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.15,
        height: 1.25,
        color: SqColors.ink,
      );

  static TextStyle get rowAmount => TextStyle(
        fontFamily: fontFamily,
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.2,
        color: SqColors.ink,
        fontFeatures: _tabular,
      );

  static TextStyle get rowSubtitle => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.3,
        color: SqColors.inkMuted,
        fontFeatures: _tabular,
      );

  static TextStyle get sectionLabel => TextStyle(
        fontFamily: fontFamily,
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.7,
        color: SqColors.inkMuted,
      );

  static TextStyle get keypadDigit => TextStyle(
        fontFamily: fontFamily,
        fontSize: 26,
        fontWeight: FontWeight.w500,
        color: SqColors.ink,
        fontFeatures: _tabular,
      );

  static TextStyle get label => TextStyle(
        fontFamily: fontFamily,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
        color: SqColors.ink,
        fontFeatures: _tabular,
      );

  static TextStyle get caption => TextStyle(
        fontFamily: fontFamily,
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: SqColors.inkMuted,
        fontFeatures: _tabular,
      );

  static TextStyle get navLabel => TextStyle(
        fontFamily: fontFamily,
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        letterSpacing: 0,
        color: SqColors.inkMuted,
      );
}
