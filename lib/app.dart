import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:aza_pos/service/pos_local_store.dart';

import 'square_pos/auth/square_auth_gate.dart';
import 'square_pos/core/square_core.dart';

class App extends StatelessWidget {
  const App({
    super.key,
    this.home,
  });

  /// Optional root widget (used by [AppBootstrapper] to crossfade cleanly
  /// inside a single [MaterialApp] without flashing between windows).
  final Widget? home;

  static final Map<String, ThemeData> _themeCache = <String, ThemeData>{};

  static ThemeData _themeFor(SqPalette palette) {
    SqColors.setActivePalette(palette);
    return _themeCache.putIfAbsent(
      palette.id,
      () => buildSquareTheme(palette),
    );
  }

  @override
  Widget build(BuildContext context) {
    final languageCode =
        context.select<PosLocalStore, String>((s) => s.languageCode);
    final appTheme = context.select<PosLocalStore, String>(
      (s) => s.storePreferences.appTheme,
    );
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final palette = SqPalettes.resolve(appTheme, platformBrightness);
    final themeData = _themeFor(palette);

    Intl.defaultLocale = languageCode;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          palette.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness:
          palette.isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.canvas,
      systemNavigationBarIconBrightness:
          palette.isDark ? Brightness.light : Brightness.dark,
      systemNavigationBarDividerColor: palette.divider,
    );

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aza POS',
      locale: Locale(languageCode),
      supportedLocales: const [
        Locale('en'),
        Locale('sw'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: themeData,
      themeAnimationDuration: const Duration(milliseconds: 180),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        final clampedScaler = media.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.25,
        );
        return SqThemeScope(
          palette: palette,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: MediaQuery(
              data: media.copyWith(textScaler: clampedScaler),
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
      home: home ?? const SquareAuthGate(),
    );
  }
}
