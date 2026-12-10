import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'service/app_crash_reporter.dart';
import 'service/app_notification_service.dart';
import 'service/app_update_service.dart';
import 'service/pos_local_store.dart';
import 'square_pos/auth/square_auth_gate.dart';
import 'square_pos/auth/square_login_screen.dart';
import 'square_pos/core/square_core.dart';

void main() {
  // The root zone is installed before the binding so even a failure during
  // binding/plugin initialization is captured instead of killing the process.
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();
      AppCrashReporter.install();
      unawaited(_bootstrap());
    },
    (error, stack) => AppCrashReporter.record(
      error,
      stack,
      context: 'RootZone',
    ),
  );
}

Future<void> _bootstrap() async {
  try {
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFFFFFFFF),
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    );
    try {
      await initializeDateFormatting();
    } catch (error, stack) {
      await AppCrashReporter.record(error, stack, context: 'DateFormatting');
    }

    final store = PosLocalStore();
    runApp(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: store),
          ChangeNotifierProvider.value(value: store.authService),
          ChangeNotifierProvider.value(value: store.salesService),
          ChangeNotifierProvider.value(value: store.inventoryService),
          ChangeNotifierProvider.value(value: store.accountingService),
        ],
        child: AppBootstrapper(store: store),
      ),
    );

    // Non-critical plugins start after the first frame so neither can block or
    // crash startup. Each is independently guarded.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_safeStartupTask(
        AppNotificationService.instance.initialize,
        context: 'Notifications',
      ));
      unawaited(_safeStartupTask(
        AppUpdateService.instance.initialize,
        context: 'InAppUpdates',
      ));
    });
  } catch (error, stack) {
    await AppCrashReporter.record(error, stack, context: 'Bootstrap');
    // Never leave the user with a blank window: render a minimal, dependency
    // free recovery UI instead.
    runApp(BootFailureApp(error: error));
  }
}

Future<void> _safeStartupTask(
  FutureOr<void> Function() task, {
  required String context,
}) async {
  try {
    await Future<void>.sync(task);
  } catch (error, stack) {
    await AppCrashReporter.record(error, stack, context: context);
  }
}

/// Last-resort UI shown if the Flutter tree itself cannot be built.
class BootFailureApp extends StatelessWidget {
  const BootFailureApp({super.key, this.error});

  final Object? error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aza POS',
      home: Scaffold(
        backgroundColor: const Color(0xFFFFFFFF),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Color(0xFFD93025),
                      size: 44,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Aza POS could not start',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF111111),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Please close and reopen the app. Your sales and inventory '
                      'data remain saved on this device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Color(0xFF707070),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 16),
                      Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF999999),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Seamless single-MaterialApp bootstrapper matching real Square POS cold launch:
/// pure #FFFFFF handoff from native splash -> minimal launch mark -> crossfade
/// straight into Welcome / Login / Checkout with zero double-window flash.
class AppBootstrapper extends StatefulWidget {
  const AppBootstrapper({
    super.key,
    required this.store,
  });

  final PosLocalStore store;

  @override
  State<AppBootstrapper> createState() => _AppBootstrapperState();
}

class _AppBootstrapperState extends State<AppBootstrapper> {
  late Future<void> _initialization = widget.store.initialize();

  void _retry() {
    setState(() {
      _initialization = widget.store.initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    return App(
      home: FutureBuilder<void>(
        future: _initialization,
        builder: (context, snapshot) {
          final Widget child;
          if (snapshot.connectionState != ConnectionState.done) {
            child = const _SquareLaunchScreen(key: ValueKey('sq-launch'));
          } else if (snapshot.hasError) {
            child = _BootstrapErrorScreen(
              key: const ValueKey('sq-launch-error'),
              error: snapshot.error,
              isSwahili: widget.store.languageCode == 'sw',
              onRetry: _retry,
            );
          } else {
            child = const SquareAuthGate(key: ValueKey('sq-auth-gate'));
          }

          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (widget, animation) {
              return FadeTransition(
                opacity: animation,
                child: widget,
              );
            },
            child: child,
          );
        },
      ),
    );
  }
}

class _SquareLaunchScreen extends StatefulWidget {
  const _SquareLaunchScreen({super.key});

  @override
  State<_SquareLaunchScreen> createState() => _SquareLaunchScreenState();
}

class _SquareLaunchScreenState extends State<_SquareLaunchScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: FadeTransition(
                opacity: _fade,
                child: ScaleTransition(
                  scale: _scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SquareLogoMark(size: 68),
                      const SizedBox(height: 16),
                      Text(
                        'Aza POS',
                        style: SqText.pageTitle.copyWith(
                          fontSize: 22,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 52,
              child: Center(
                child: SizedBox(
                  width: 112,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(SqRadius.pill),
                    child: LinearProgressIndicator(
                      minHeight: 2.5,
                      backgroundColor: SqColors.pillFill,
                      color: SqColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BootstrapErrorScreen extends StatelessWidget {
  const _BootstrapErrorScreen({
    super.key,
    required this.error,
    required this.isSwahili,
    required this.onRetry,
  });

  final Object? error;
  final bool isSwahili;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SqColors.canvas,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.error_outline_rounded,
                  color: SqColors.negativeFg,
                  size: 44,
                ),
                const SizedBox(height: 14),
                Text(
                  isSwahili
                      ? 'Aza POS haikuweza kuanza'
                      : 'Aza POS could not start',
                  textAlign: TextAlign.center,
                  style: SqText.pageTitle.copyWith(fontSize: 19),
                ),
                const SizedBox(height: 8),
                Text(
                  error?.toString() ??
                      (isSwahili
                          ? 'Hitilafu isiyojulikana wakati wa kuanza'
                          : 'Unknown error during startup'),
                  textAlign: TextAlign.center,
                  style: SqText.rowSubtitle.copyWith(height: 1.45),
                ),
                const SizedBox(height: 24),
                SqPrimaryPillButton(
                  label: isSwahili ? 'Jaribu tena' : 'Try again',
                  onPressed: onRetry,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
