import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Shared Aza POS / Aza Market pure monochrome design tokens.
/// Matches `lib/square_pos/core/square_tokens.dart` and `square_theme.dart`
/// so both Aza apps share identical surfaces, dividers, typography, and CTAs.
class MarketplaceTheme {
  MarketplaceTheme._();

  // Surfaces (breathable native Android consumer canvas + pure white cards)
  static const Color canvas = Color(0xFFFFFFFF);
  static const Color homeCanvas = Color(0xFFF6F7F9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color card = Color(0xFFFFFFFF);
  static const Color surfaceSubtle = Color(0xFFF5F6F8);
  static const Color mutedSurface = Color(0xFFF1F3F5);
  static const Color controlFill = Color(0xFFF1F3F5);
  static const Color pillFill = Color(0xFFECEEF1);

  // Ultra-subtle hairlines & soft borders (no harsh boxy wireframes)
  static const Color hairline = Color(0xFFF0F1F3);
  static const Color cardBorder = Color(0x0D0F172A);
  static const Color divider = Color(0xFFE7E9EC);
  static const Color border = Color(0xFFE5E7EB);
  static const Color borderStrong = Color(0xFFD1D5DB);

  // Primary action & rich charcoal ink hierarchy
  static const Color primary = Color(0xFF111827);
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color ink = Color(0xFF111827);
  static const Color inkSecondary = Color(0xFF4B5563);
  static const Color subInk = Color(0xFF6B7280);
  static const Color inkTertiary = Color(0xFF9CA3AF);
  static const Color chevron = Color(0xFF9CA3AF);
  static const Color disabledFill = Color(0xFFE5E7EB);
  static const Color disabledInk = Color(0xFF9CA3AF);
  static const Color dragHandle = Color(0xFFD1D5DB);
  static const Color splash = Color(0x0D111827);
  static const Color highlight = Color(0x08111827);
  static const Color selection = Color(0x26111827);

  // Restrained 2% semantic accents (Fresh Market Green, Action Blue, Star Amber)
  static const Color accentBlue = Color(0xFF006AFF);
  static const Color accentBlueTint = Color(0xFFEBF3FF);
  static const Color positiveFg = Color(0xFF0A8754);
  static const Color positiveBg = Color(0xFFE8F5EE);
  static const Color danger = Color(0xFFE11D48);
  static const Color negativeBg = Color(0xFFFFF1F2);
  static const Color warningFg = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color star = Color(0xFFF59E0B);

  // Legacy aliases kept for backwards compatibility
  static const Color obsidian = primary;
  static const Color brandPrimary = primary;
  static const Color brandDark = primary;
  static const Color brandSoft = controlFill;
  static const Color warning = warningFg;
  static const Color warningSoft = warningBg;

  static const List<Color> avatarTones = <Color>[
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
      avatarTones[seed.trim().hashCode.abs() % avatarTones.length];

  static String monogramFor(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    if (trimmed.length == 1) return trimmed.toUpperCase();
    return '${trimmed[0].toUpperCase()}${trimmed[1].toLowerCase()}';
  }

  /// Soft ambient elevation for elevated consumer cards on `#F6F7F9` canvas
  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0C0F172A),
      blurRadius: 16,
      offset: Offset(0, 4),
    ),
    BoxShadow(
      color: Color(0x060F172A),
      blurRadius: 4,
      offset: Offset(0, 1),
    ),
  ];

  /// Crisp border + whisper shadow decoration for elevated white consumer cards
  static BoxDecoration elevatedCard({
    double radius = AzaRadius.lg,
    Color color = surface,
    bool highlighted = false,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: highlighted ? positiveFg : cardBorder,
        width: highlighted ? 1.4 : 1,
      ),
      boxShadow: cardShadow,
    );
  }

  /// Whisper shadow for floating controls sitting over photography or maps
  static const List<BoxShadow> dishDashShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x160F172A),
      blurRadius: 12,
      offset: Offset(0, 3),
    ),
  ];

  static ThemeData build() {
    const scheme = ColorScheme.light(
      primary: primary,
      onPrimary: onPrimary,
      secondary: accentBlue,
      onSecondary: Colors.white,
      error: danger,
      onError: Colors.white,
      surface: surface,
      onSurface: ink,
      onSurfaceVariant: subInk,
      outline: border,
      outlineVariant: hairline,
      surfaceTint: Colors.transparent,
    );

    final textTheme = Typography.material2021().black.apply(
          fontFamily: AzaText.fontFamily,
          bodyColor: ink,
          displayColor: ink,
        );

    const overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: canvas,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: divider,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AzaText.fontFamily,
      textTheme: textTheme,
      colorScheme: scheme,
      scaffoldBackgroundColor: canvas,
      canvasColor: canvas,
      cardColor: surface,
      dividerColor: divider,
      splashColor: splash,
      highlightColor: highlight,
      hoverColor: controlFill,
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        toolbarHeight: AzaSize.toolbarHeight,
        systemOverlayStyle: overlayStyle,
        titleTextStyle: AzaText.pageTitle.copyWith(fontSize: 18),
        shape: const Border(bottom: BorderSide(color: divider)),
      ),
      cardTheme: CardThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          side: const BorderSide(color: border),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: divider,
        thickness: 1,
        space: 1,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: surface,
        elevation: 0,
        showDragHandle: false,
        dragHandleColor: dragHandle,
        dragHandleSize: Size(36, 4),
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(AzaRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AzaRadius.lg),
          side: const BorderSide(color: border),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surface,
        surfaceTintColor: Colors.transparent,
        elevation: 4,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          side: const BorderSide(color: border),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return disabledInk;
          return Colors.white;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return disabledFill;
          if (states.contains(WidgetState.selected)) return primary;
          return border;
        }),
        trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: primary,
        linearTrackColor: pillFill,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSubtle,
        isDense: true,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        hintStyle: AzaText.rowSubtitle.copyWith(fontSize: 14.5),
        labelStyle: AzaText.rowSubtitle.copyWith(fontSize: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          borderSide: const BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          borderSide: const BorderSide(color: border, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          borderSide: const BorderSide(color: ink, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AzaRadius.md),
          borderSide: const BorderSide(color: danger, width: 1.2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          disabledBackgroundColor: disabledFill,
          disabledForegroundColor: disabledInk,
          elevation: 0,
          minimumSize: const Size(64, AzaSize.buttonHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: AzaRadius.actionShape,
          textStyle: AzaText.button,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: ink,
          elevation: 0,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: const BorderSide(color: borderStrong),
          shape: AzaRadius.actionShape,
          textStyle: AzaText.button.copyWith(color: ink),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: ink,
          minimumSize: const Size(44, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: AzaText.button.copyWith(fontSize: 14, color: ink),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: ink,
        elevation: 2,
        contentTextStyle: AzaText.rowTitle.copyWith(
          color: canvas,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        shape: const StadiumBorder(),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: ink,
        selectionColor: selection,
        selectionHandleColor: ink,
      ),
    );
  }
}

class AzaRadius {
  AzaRadius._();

  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double sheet = 24.0;
  static const double pill = 9999.0;
  static const OutlinedBorder actionShape = StadiumBorder();
}

class AzaSpace {
  AzaSpace._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 20.0;
  static const double xxl = 24.0;
}

class AzaSize {
  AzaSize._();

  static const double toolbarHeight = 54.0;
  static const double rowHeight = 56.0;
  static const double rowHeightCompact = 52.0;
  static const double buttonHeight = 52.0;
  static const double controlHeight = 46.0;
  static const double chipBarHeight = 44.0;
}

/// Exact Aza POS `AzaRoboto` type scale with tabular monetary figures.
class AzaText {
  AzaText._();

  static const String fontFamily = 'AzaRoboto';
  static const List<FontFeature> tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static const TextStyle pageTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 23,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.18,
    color: MarketplaceTheme.ink,
  );

  static const TextStyle modalTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    color: MarketplaceTheme.ink,
  );

  static const TextStyle kpiValue = TextStyle(
    fontFamily: fontFamily,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.45,
    height: 1.12,
    color: MarketplaceTheme.ink,
    fontFeatures: tabular,
  );

  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.15,
    color: MarketplaceTheme.onPrimary,
    fontFeatures: tabular,
  );

  static const TextStyle rowTitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.15,
    height: 1.25,
    color: MarketplaceTheme.ink,
  );

  static const TextStyle rowAmount = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: MarketplaceTheme.ink,
    fontFeatures: tabular,
  );

  static const TextStyle rowSubtitle = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.3,
    color: MarketplaceTheme.subInk,
    fontFeatures: tabular,
  );

  static const TextStyle sectionLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.7,
    color: MarketplaceTheme.subInk,
  );

  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: MarketplaceTheme.ink,
    fontFeatures: tabular,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    fontWeight: FontWeight.w400,
    color: MarketplaceTheme.subInk,
    fontFeatures: tabular,
  );

  static const TextStyle navLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: MarketplaceTheme.subInk,
  );
}

String formatTzs(num amount) {
  final rounded = amount.round();
  final digits = rounded.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write(',');
    }
  }
  final prefix = rounded < 0 ? '-TZS ' : 'TZS ';
  return '$prefix$buf';
}

String formatShortTzs(num amount) {
  if (amount >= 1000) {
    final k = amount / 1000;
    return k == k.roundToDouble() ? '${k.round()}k' : '${k.toStringAsFixed(1)}k';
  }
  return '${amount.round()}';
}
