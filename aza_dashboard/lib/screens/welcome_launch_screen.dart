import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/location_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';
import 'customer_auth_screen.dart';

/// Clean first-launch welcome screen matching Aza POS's calm monochrome launch:
/// Brand header + language toggle, full-bleed photo, crisp headline, and a
/// direct OS location permission prompt (`Allow location`) + `Not now` bypass.
class WelcomeLaunchScreen extends StatefulWidget {
  const WelcomeLaunchScreen({super.key, required this.onContinue});

  final VoidCallback onContinue;

  @override
  State<WelcomeLaunchScreen> createState() => _WelcomeLaunchScreenState();
}

class _WelcomeLaunchScreenState extends State<WelcomeLaunchScreen> {
  bool _locating = false;

  Future<void> _allowLocation(MarketplaceState state) async {
    if (_locating) return;
    HapticFeedback.selectionClick();
    setState(() => _locating = true);
    final res = await LocationService().detectCurrentLocation();
    if (!mounted) return;
    setState(() => _locating = false);

    if (res.ok && res.location != null) {
      final loc = res.location!;
      state.setLiveGpsLocation(
        latitude: loc.latitude,
        longitude: loc.longitude,
        area: loc.area,
        street: loc.street,
      );
    } else if (res.errorMessage != null) {
      showAzaToast(context, res.errorMessage!);
    }

    state.completeWelcome();
    widget.onContinue();
  }

  void _continueWithoutLocation(MarketplaceState state) {
    HapticFeedback.selectionClick();
    state.completeWelcome();
    widget.onContinue();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;

    final photo = Image.asset(
      'assets/images/shop_store.jpg',
      fit: BoxFit.cover,
      alignment: const Alignment(0, -0.2),
      cacheWidth: 900,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) =>
          const ColoredBox(color: MarketplaceTheme.surfaceSubtle),
    );

    final actions = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            sw ? 'Nunua maduka ya karibu' : 'Shop nearby stores',
            style: AzaText.pageTitle.copyWith(fontSize: 32, height: 1.1),
          ),
          const SizedBox(height: 8),
          Text(
            sw
                ? 'Ruhusu eneo lako ili uone maduka yaliyo karibu nawe na bei halisi.'
                : 'Allow location access to see nearby shops and live prices around you.',
            style: AzaText.rowSubtitle.copyWith(fontSize: 14.5, height: 1.4),
          ),
          const SizedBox(height: 24),
          AzaPrimaryPillButton(
            label: _locating
                ? (sw ? 'Inatambua eneo...' : 'Finding your location...')
                : (sw ? 'Ruhusu eneo lako' : 'Allow location'),
            busy: _locating,
            onPressed: _locating ? null : () => _allowLocation(state),
          ),
          const SizedBox(height: 10),
          AzaSecondaryPillButton(
            label: sw ? 'Baadaye' : 'Not now',
            onPressed:
                _locating ? null : () => _continueWithoutLocation(state),
          ),
          const SizedBox(height: 8),
          Center(
            child: TextButton(
              onPressed: _locating
                  ? null
                  : () async {
                      HapticFeedback.selectionClick();
                      final signedIn = await openCustomerAuthScreen(
                        context,
                        initialMode: CustomerAuthMode.signIn,
                      );
                      if (signedIn && mounted) {
                        state.completeWelcome();
                        widget.onContinue();
                      }
                    },
              child: Text(
                sw
                    ? 'Una akaunti? Ingia au fungua akaunti'
                    : 'Sign in or create account',
                style: AzaText.label.copyWith(
                  fontSize: 13,
                  color: MarketplaceTheme.inkSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: MarketplaceTheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: [
                  Image.asset(
                    'assets/images/app_logo.png',
                    width: 32,
                    height: 32,
                    errorBuilder: (_, _, _) => const Icon(
                      AzaIcons.shopActive,
                      size: 26,
                      color: MarketplaceTheme.ink,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text('Aza Market', style: AzaText.modalTitle),
                  const Spacer(),
                  TextButton.icon(
                    icon: const Icon(Icons.language_outlined, size: 18),
                    label: Text(sw ? 'English' : 'Kiswahili'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      state.toggleLanguage();
                    },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final controls = SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Center(child: actions),
                  );
                  if (box.maxWidth >= 760) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: photo),
                        Expanded(child: Center(child: controls)),
                      ],
                    );
                  }
                  if (box.maxHeight < 400) return Center(child: controls);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: photo),
                      controls,
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
