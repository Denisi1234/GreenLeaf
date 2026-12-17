import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../services/aza_pos_api_client.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/address_picker_sheet.dart';
import '../widgets/aza_ui.dart';
import 'favorites_screen.dart';
import 'shopping_list_screen.dart';

/// Consumer Account screen modeled directly on Aza POS's `SquareMoreScreen`:
/// - Calm identity row + clean hairline navigation rows
/// - Secondary power tools (Shopping List Comparator & Price Alerts) live on
///   the dedicated `ShoppingToolsScreen` supporting screen
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, this.onOpenOrdersTab});
  final VoidCallback? onOpenOrdersTab;

  Future<void> _showEditProfile(
    BuildContext context,
    MarketplaceState state,
  ) async {
    final nameCtrl = TextEditingController(text: state.customerName);
    final phoneCtrl = TextEditingController(text: state.customerPhone);
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => AzaSheetScope(
        disposables: <ChangeNotifier>[nameCtrl, phoneCtrl],
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AzaModalHeader(
                  title: 'Edit profile',
                  actionLabel: 'Save',
                  onAction: () {
                    state.updateCustomerProfile(
                      name: nameCtrl.text,
                      phone: phoneCtrl.text,
                    );
                    Navigator.of(ctx).pop();
                    showAzaToast(context, 'Profile updated');
                  },
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        controller: nameCtrl,
                        decoration:
                            const InputDecoration(labelText: 'Full Name'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration:
                            const InputDecoration(labelText: 'Phone Number'),
                      ),
                      const SizedBox(height: 16),
                      AzaPrimaryPillButton(
                        label: 'Save changes',
                        onPressed: () {
                          state.updateCustomerProfile(
                            name: nameCtrl.text,
                            phone: phoneCtrl.text,
                          );
                          Navigator.of(ctx).pop();
                          showAzaToast(context, 'Profile updated');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showPaymentMethods(
    BuildContext context,
    MarketplaceState state,
  ) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AzaModalHeader(title: 'Default payment method'),
            ...PaymentMethod.values.map((method) {
              final selected = state.defaultPaymentMethod == method;
              return AzaRow(
                leading: Icon(
                  method == PaymentMethod.card
                      ? Icons.credit_card_outlined
                      : method == PaymentMethod.cash
                          ? Icons.payments_outlined
                          : Icons.smartphone_rounded,
                  size: 20,
                  color: MarketplaceTheme.ink,
                ),
                title: method.label,
                subtitle: method.hint,
                trailing: Icon(
                  selected
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 20,
                  color: selected
                      ? MarketplaceTheme.primary
                      : MarketplaceTheme.borderStrong,
                ),
                onTap: () {
                  state.setDefaultPaymentMethod(method);
                  Navigator.of(ctx).pop();
                  showAzaToast(context, 'Default payment: ${method.label}');
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showSignInSheet(
    BuildContext context,
    MarketplaceState state,
  ) async {
    final phoneCtrl = TextEditingController(text: state.customerPhone);
    final passCtrl = TextEditingController();
    var loading = false;
    String? err;

    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => AzaSheetScope(
        disposables: <ChangeNotifier>[phoneCtrl, passCtrl],
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding:
                  EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const AzaModalHeader(
                      title: 'Sign in',
                      subtitle: 'Sync your orders and saved items',
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: passCtrl,
                            obscureText: true,
                            decoration:
                                const InputDecoration(labelText: 'Password'),
                          ),
                          if (err != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              err!,
                              style: AzaText.caption.copyWith(
                                color: MarketplaceTheme.danger,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          AzaPrimaryPillButton(
                            busy: loading,
                            label: 'Continue',
                            onPressed: loading
                                ? null
                                : () async {
                                    setSheetState(() {
                                      loading = true;
                                      err = null;
                                    });
                                    try {
                                      await state.connectAzaPos(
                                        AzaPosApiClient.defaultApiBaseUrl,
                                        phoneCtrl.text.trim(),
                                        passCtrl.text,
                                      );
                                      if (!ctx.mounted) return;
                                      Navigator.of(ctx).pop();
                                      showAzaToast(context, 'Signed in');
                                    } catch (e) {
                                      setSheetState(() {
                                        loading = false;
                                        err = e.toString();
                                      });
                                    }
                                  },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _showHelpSheet(BuildContext context) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AzaModalHeader(title: 'Help & Support'),
            const Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('How ordering works', style: AzaText.modalTitle),
                  SizedBox(height: 8),
                  Text(
                    '1. Pick a nearby shop and add products to your cart.\n'
                    '2. Compare prices across participating shops before checkout.\n'
                    '3. Choose Shop Pickup or tap Open Bolt to book courier delivery.',
                    style: AzaText.rowSubtitle,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Support hours: Mon–Sun, 07:00 – 22:00 EAT',
                    style: AzaText.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showPrivacyAndTermsSheet(BuildContext context) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.72,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              const AzaModalHeader(
                title: 'Privacy & Terms',
                subtitle: 'Aza Market · Version 1.0.0',
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: const [
                    _PolicyBlock(
                      heading: 'Location privacy',
                      body:
                          'Location access is optional and only requested when you allow GPS to discover nearby participating shops and calculate real distances. You can also search any place or drop a pin on the map at any time.',
                    ),
                    _PolicyBlock(
                      heading: 'Live shop prices & confirmation',
                      body:
                          'Product catalogues, stock counts, and prices are published directly by participating local shops via Aza POS. Final item availability and checkout totals are confirmed by the shop.',
                    ),
                    _PolicyBlock(
                      heading: 'Courier delivery via Bolt',
                      body:
                          'When you choose delivery, Aza Market copies your pickup and drop-off addresses and opens the Bolt application so you can request delivery directly with transparent courier pricing.',
                    ),
                    _PolicyBlock(
                      heading: 'Receipts & account data',
                      body:
                          'Downloaded PDF receipts are stored locally on your device. Saved addresses, favorites, and price alerts remain under your control and can be edited or removed anytime.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final addr = state.activeAddress;

    return Column(
      children: [
        AzaTopBar(title: sw ? 'Akaunti' : 'Account'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              // Identity row matching Aza POS `SquareMoreScreen`
              AzaRow(
                minHeight: 76,
                leading: AzaAvatar(name: state.customerName, size: 46),
                title: state.customerName,
                subtitle: state.customerPhone,
                trailing: Text(
                  sw ? 'Hariri' : 'Edit',
                  style: AzaText.label.copyWith(
                    color: MarketplaceTheme.accentBlue,
                  ),
                ),
                showChevron: true,
                showDivider: false,
                onTap: () => _showEditProfile(context, state),
              ),

              const AzaSectionHeader(
                title: 'SHOPPING',
                subtleBackground: true,
              ),
              AzaRow(
                leading: const Icon(
                  Icons.location_on_outlined,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Anuani za Uwasilishaji' : 'Delivery Addresses',
                subtitle: '${addr.label} · ${addr.street}',
                showChevron: true,
                onTap: () => showAddressPickerSheet(context),
              ),
              AzaRow(
                leading: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Njia za Malipo' : 'Payment Methods',
                subtitle: state.defaultPaymentMethod.label,
                showChevron: true,
                onTap: () => _showPaymentMethods(context, state),
              ),
              AzaRow(
                leading: const Icon(
                  Icons.favorite_border_rounded,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Maduka & Bidhaa Zilizohifadhiwa' : 'Saved Shops & Items',
                trailingText: '${state.savedCount}',
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const FavoritesScreen(),
                    ),
                  );
                },
              ),
              AzaRow(
                leading: const Icon(
                  Icons.tune_rounded,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Zana za Ununuzi' : 'Shopping Tools',
                subtitle: sw
                    ? 'Linganisha orodha & tahadhari za bei'
                    : 'Compare lists & price alerts',
                trailingText: state.priceAlerts.isNotEmpty
                    ? '${state.priceAlerts.length}'
                    : null,
                showChevron: true,
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ShoppingToolsScreen(),
                    ),
                  );
                },
              ),
              AzaRow(
                leading: const Icon(
                  Icons.receipt_long_outlined,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Historia ya Oda' : 'Order History',
                trailingText: '${state.orders.length}',
                showChevron: true,
                showDivider: false,
                onTap: onOpenOrdersTab,
              ),

              const AzaSectionHeader(
                title: 'PREFERENCES',
                subtleBackground: true,
              ),
              AzaSwitchRow(
                leading: const Icon(
                  Icons.language_rounded,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: 'Kiswahili',
                subtitle: sw
                    ? 'Lugha ya sasa: Kiswahili'
                    : 'Switch app language to Swahili',
                value: sw,
                onChanged: (_) => state.toggleLanguage(),
              ),
              AzaRow(
                leading: const Icon(
                  Icons.help_outline_rounded,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Msaada' : 'Help & Support',
                showChevron: true,
                onTap: () => _showHelpSheet(context),
              ),
              AzaRow(
                leading: const Icon(
                  Icons.verified_user_outlined,
                  size: 21,
                  color: MarketplaceTheme.ink,
                ),
                title: sw ? 'Faragha na Masharti' : 'Privacy & Terms',
                subtitle: sw
                    ? 'Sera ya eneo, bei na risiti'
                    : 'Location, live prices & Bolt disclosure',
                showChevron: true,
                showDivider: false,
                onTap: () => _showPrivacyAndTermsSheet(context),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 14),
                child: AzaOutlinedActionButton(
                  icon: state.session != null
                      ? Icons.logout_rounded
                      : Icons.person_outline_rounded,
                  label:
                      state.session != null ? 'Sign out' : 'Sign in to account',
                  textColor: state.session != null
                      ? MarketplaceTheme.danger
                      : MarketplaceTheme.ink,
                  onPressed: state.session != null
                      ? () async {
                          final ok = await showAzaConfirmSheet(
                            context,
                            title: 'Sign out',
                            message: 'Sign out of your account on this device?',
                            confirmLabel: 'Sign out',
                            cancelLabel: 'Cancel',
                          );
                          if (ok) state.disconnectAzaPos();
                        }
                      : () => _showSignInSheet(context, state),
                ),
              ),

              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Image.asset(
                      'assets/images/app_logo.png',
                      width: 20,
                      height: 20,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                    const SizedBox(width: 6),
                    const Text('Aza Market · v1.0.0', style: AzaText.caption),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Supporting screen grouping Shopping List Comparator and active Price Alerts
/// so the main Account screen remains short and calm.
class ShoppingToolsScreen extends StatelessWidget {
  const ShoppingToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final alerts = state.priceAlerts;

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Zana za Ununuzi' : 'Shopping Tools',
            leading: AzaCircleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).pop(),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                AzaSectionHeader(
                  title: sw ? 'ULINGANISHAJI' : 'COMPARISON',
                  subtleBackground: true,
                ),
                AzaRow(
                  leading: const Icon(
                    Icons.checklist_rounded,
                    size: 21,
                    color: MarketplaceTheme.ink,
                  ),
                  title: sw ? 'Linganisha Orodha' : 'Shopping List Comparator',
                  subtitle: sw
                      ? 'Linganisha jumla ya bidhaa nyingi kwa maduka'
                      : 'Compare a full shopping list across nearby shops',
                  showChevron: true,
                  showDivider: false,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const ShoppingListScreen(),
                      ),
                    );
                  },
                ),

                AzaSectionHeader(
                  title: sw
                      ? 'TAHADHARI ZA BEI (${alerts.length})'
                      : 'PRICE ALERTS (${alerts.length})',
                  subtleBackground: true,
                ),
                if (alerts.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                    child: Text(
                      sw
                          ? 'Hakuna tahadhari bado. Fungua bidhaa yoyote kisha chagua "Price history & alerts".'
                          : 'No active price alerts yet. Open any product and tap "Price history & alerts" to set a target price.',
                      style: AzaText.rowSubtitle,
                    ),
                  )
                else
                  ...alerts.map(
                    (alert) => AzaRow(
                      leading: const Icon(
                        Icons.notifications_active_outlined,
                        size: 20,
                        color: MarketplaceTheme.positiveFg,
                      ),
                      title: alert.productName,
                      subtitle:
                          'Notify at ${formatTzs(alert.targetPriceTzs)} or below',
                      trailing: AzaCircleButton(
                        size: 32,
                        iconSize: 16,
                        icon: Icons.close_rounded,
                        onTap: () => state.removePriceAlert(alert.productId),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PolicyBlock extends StatelessWidget {
  const _PolicyBlock({required this.heading, required this.body});

  final String heading;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: AzaText.modalTitle.copyWith(fontSize: 15)),
          const SizedBox(height: 4),
          Text(
            body,
            style: AzaText.rowSubtitle.copyWith(height: 1.45),
          ),
        ],
      ),
    );
  }
}
