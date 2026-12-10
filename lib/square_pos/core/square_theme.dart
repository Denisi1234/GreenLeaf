import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'square_tokens.dart';

/// Builds the active Square POS [ThemeData] for [palette] (defaults to
/// pure Square monochrome Light) and synchronizes [SqColors] tokens.
ThemeData buildSquareTheme([SqPalette? palette]) {
  final p = palette ?? SqPalettes.light;
  SqColors.setActivePalette(p);

  final baseTypography = p.isDark
      ? Typography.material2021().white
      : Typography.material2021().black;

  final textTheme = baseTypography.apply(
    fontFamily: SqText.fontFamily,
    bodyColor: p.ink,
    displayColor: p.ink,
  );

  final colorScheme = p.isDark
      ? ColorScheme.dark(
          primary: p.primary,
          onPrimary: p.onPrimary,
          secondary: p.accentBlue,
          onSecondary: Colors.white,
          error: p.destructiveFill,
          onError: Colors.white,
          surface: p.surface,
          onSurface: p.ink,
          onSurfaceVariant: p.inkMuted,
          outline: p.border,
          outlineVariant: p.hairline,
          surfaceTint: Colors.transparent,
        )
      : ColorScheme.light(
          primary: p.primary,
          onPrimary: p.onPrimary,
          secondary: p.accentBlue,
          onSecondary: Colors.white,
          error: p.destructiveFill,
          onError: Colors.white,
          surface: p.surface,
          onSurface: p.ink,
          onSurfaceVariant: p.inkMuted,
          outline: p.border,
          outlineVariant: p.hairline,
          surfaceTint: Colors.transparent,
        );

  final overlayStyle = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
    statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: p.canvas,
    systemNavigationBarIconBrightness:
        p.isDark ? Brightness.light : Brightness.dark,
    systemNavigationBarDividerColor: p.divider,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: p.brightness,
    fontFamily: SqText.fontFamily,
    textTheme: textTheme,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: p.canvas,
    canvasColor: p.canvas,
    cardColor: p.surface,
    dividerColor: p.divider,
    splashColor: p.splash,
    highlightColor: p.highlight,
    hoverColor: p.controlFill,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: CupertinoPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
      },
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: p.canvas,
      foregroundColor: p.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: SqSize.toolbarHeight,
      systemOverlayStyle: overlayStyle,
      titleTextStyle: SqText.pageTitle.copyWith(fontSize: 18, color: p.ink),
      shape: Border(bottom: BorderSide(color: p.divider)),
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        side: BorderSide(color: p.border),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: p.divider,
      thickness: 1,
      space: 1,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: p.surface,
      elevation: 0,
      showDragHandle: false,
      dragHandleColor: p.dragHandle,
      dragHandleSize: const Size(36, 4),
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(SqRadius.sheet)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SqRadius.lg),
        side: BorderSide(color: p.border),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: p.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        side: BorderSide(color: p.border),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return p.disabledInk;
        if (states.contains(WidgetState.selected)) return p.onPrimary;
        return p.switchInactiveThumb;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return p.disabledFill;
        if (states.contains(WidgetState.selected)) return p.primary;
        return p.border;
      }),
      trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.primary,
      linearTrackColor: p.pillFill,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surfaceSubtle,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: SqText.rowSubtitle.copyWith(fontSize: 14.5, color: p.inkMuted),
      labelStyle: SqText.rowSubtitle.copyWith(fontSize: 14, color: p.inkMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        borderSide: BorderSide(color: p.border, width: 1),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        borderSide: BorderSide(color: p.border, width: 1),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        borderSide: BorderSide(color: p.ink, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        borderSide: BorderSide(color: p.negativeFg, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(SqRadius.md),
        borderSide: BorderSide(color: p.negativeFg, width: 1.5),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: p.primary,
        foregroundColor: p.onPrimary,
        disabledBackgroundColor: p.disabledFill,
        disabledForegroundColor: p.disabledInk,
        elevation: 0,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: SqRadius.actionShape,
        textStyle: SqText.button.copyWith(color: p.onPrimary),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: Colors.transparent,
        foregroundColor: p.ink,
        elevation: 0,
        minimumSize: const Size(64, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        side: BorderSide(color: p.borderStrong),
        shape: SqRadius.actionShape,
        textStyle: SqText.button.copyWith(color: p.ink),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.ink,
        minimumSize: const Size(44, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: SqText.button.copyWith(fontSize: 14, color: p.ink),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: p.ink,
      elevation: 2,
      contentTextStyle: SqText.rowTitle.copyWith(
        color: p.canvas,
        fontSize: 13.5,
        fontWeight: FontWeight.w500,
      ),
      shape: const StadiumBorder(),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.ink,
      selectionColor: p.selection,
      selectionHandleColor: p.ink,
    ),
  );
}
