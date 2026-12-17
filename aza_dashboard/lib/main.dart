import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'models/marketplace_models.dart';
import 'screens/basket_screen.dart';
import 'screens/discover_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/stores_screen.dart';
import 'screens/welcome_launch_screen.dart';
import 'state/marketplace_state.dart';
import 'theme/marketplace_theme.dart';
import 'widgets/app_chrome.dart';
import 'widgets/aza_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Production-grade error resilience: log cleanly without crashing the UI
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('[AzaMarket] FlutterError: ${details.exceptionAsString()}');
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    debugPrint('[AzaMarket] PlatformError: $error');
    return true;
  };
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: MarketplaceTheme.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 32,
                color: MarketplaceTheme.subInk,
              ),
              const SizedBox(height: 10),
              const Text(
                'Something went wrong displaying this view.',
                textAlign: TextAlign.center,
                style: AzaText.modalTitle,
              ),
              const SizedBox(height: 4),
              Text(
                kDebugMode ? details.exceptionAsString() : 'Please try again.',
                textAlign: TextAlign.center,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AzaText.caption,
              ),
            ],
          ),
        ),
      ),
    );
  };

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: MarketplaceTheme.surface,
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: MarketplaceTheme.hairline,
    ),
  );

  final state = MarketplaceState(initialWelcomeComplete: false);
  await state.hydrate();

  runApp(AzaMarketApp(state: state));
}

class _AzaScrollBehavior extends MaterialScrollBehavior {
  const _AzaScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return StretchingOverscrollIndicator(
      axisDirection: details.direction,
      child: child,
    );
  }
}

class AzaMarketApp extends StatelessWidget {
  const AzaMarketApp({super.key, this.state});

  final MarketplaceState? state;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MarketplaceState>(
      create: (_) => state ?? MarketplaceState(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Aza Market',
        theme: MarketplaceTheme.build(),
        scrollBehavior: const _AzaScrollBehavior(),
        home: const _AppEntryGate(),
      ),
    );
  }
}

class _AppEntryGate extends StatelessWidget {
  const _AppEntryGate();

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: state.hasCompletedWelcome
          ? const _MarketplaceShell(key: ValueKey<String>('shell'))
          : WelcomeLaunchScreen(
              key: const ValueKey<String>('welcome'),
              onContinue: () {},
            ),
    );
  }
}

class _MarketplaceShell extends StatefulWidget {
  const _MarketplaceShell({super.key});

  @override
  State<_MarketplaceShell> createState() => _MarketplaceShellState();
}

class _MarketplaceShellState extends State<_MarketplaceShell> {
  int _tabIndex = 0;
  int _mapOpenTrigger = 0;

  void _openShopsOnMap() {
    setState(() {
      _mapOpenTrigger++;
      _tabIndex = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final activeOrderCount = state.orders
        .where((o) => o.stage != OrderStage.completed)
        .length;

    final pages = <Widget>[
      DiscoverScreen(
        onOpenStoresTab: () => setState(() => _tabIndex = 1),
        onOpenStoresMap: _openShopsOnMap,
        onOpenBasket: () => setState(() => _tabIndex = 2),
        onOrderPlaced: () => setState(() => _tabIndex = 3),
        onOpenOrdersTab: () => setState(() => _tabIndex = 3),
      ),
      StoresScreen(openMapTrigger: _mapOpenTrigger),
      BasketScreen(
        embedded: true,
        onOrderPlaced: () => setState(() => _tabIndex = 3),
        onBrowseShops: () => setState(() => _tabIndex = 1),
      ),
      OrdersScreen(
        onBrowseShops: () => setState(() => _tabIndex = 1),
        onOpenCart: () => setState(() => _tabIndex = 2),
      ),
      ProfileScreen(
        onOpenOrdersTab: () => setState(() => _tabIndex = 3),
      ),
    ];

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: MarketplaceTheme.homeCanvas,
        body: IndexedStack(
          index: _tabIndex,
          children: List<Widget>.generate(pages.length, (i) {
            return AnimatedOpacity(
              opacity: _tabIndex == i ? 1.0 : 0.0,
              duration: const Duration(milliseconds: 170),
              curve: Curves.easeOutCubic,
              child: pages[i],
            );
          }),
        ),
        bottomNavigationBar: AppBottomNav(
          currentIndex: _tabIndex,
          onTap: (i) => setState(() => _tabIndex = i),
          items: <BottomNavItem>[
            BottomNavItem(
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: sw ? 'Nyumbani' : 'Home',
            ),
            BottomNavItem(
              icon: AzaIcons.shop,
              activeIcon: AzaIcons.shopActive,
              label: sw ? 'Maduka' : 'Shops',
            ),
            BottomNavItem(
              icon: AzaIcons.cart,
              activeIcon: AzaIcons.cartActive,
              label: sw ? 'Kikapu' : 'Cart',
              badgeCount: state.cartCount,
            ),
            BottomNavItem(
              icon: Icons.receipt_long_outlined,
              activeIcon: Icons.receipt_long_rounded,
              label: sw ? 'Oda' : 'Orders',
              badgeCount: activeOrderCount,
            ),
            BottomNavItem(
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: sw ? 'Akaunti' : 'Account',
            ),
          ],
        ),
      ),
    );
  }
}
