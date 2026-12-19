import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../services/bolt_launcher_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/address_picker_sheet.dart';
import '../widgets/aza_ui.dart';
import 'customer_auth_screen.dart';
import 'order_receipt_screen.dart';

/// Dedicated Stage-2 Checkout screen separated from Basket Review so each step
/// stays calm, focused, and easy to complete on a small screen.
class CheckoutConfirmScreen extends StatefulWidget {
  const CheckoutConfirmScreen({super.key});

  @override
  State<CheckoutConfirmScreen> createState() => _CheckoutConfirmScreenState();
}

class _CheckoutConfirmScreenState extends State<CheckoutConfirmScreen> {
  FulfilmentType _fulfilment = FulfilmentType.delivery;
  late PaymentMethod _paymentMethod;
  late final TextEditingController _phoneCtrl;
  final BoltLauncherService _boltLauncher = BoltLauncherService();
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final state = context.read<MarketplaceState>();
    _paymentMethod = state.defaultPaymentMethod;
    _phoneCtrl = TextEditingController(text: state.customerPhone);
  }

  @override
  void dispose() {
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _launchBoltApp(
    BuildContext context,
    MarketplaceShop shop,
    String dropoffAddress, {
    String? orderId,
  }) async {
    final res = await _boltLauncher.openBoltForDelivery(
      shopName: shop.name,
      shopAddress: shop.address,
      dropoffAddress: dropoffAddress,
      orderId: orderId,
    );
    if (!context.mounted) return;
    final message = switch (res.status) {
      BoltLaunchStatus.openedBoltApp =>
        'Opening Bolt app — pickup & drop-off copied',
      BoltLaunchStatus.openedStoreOrWeb =>
        'Opened Bolt — pickup & drop-off copied',
      BoltLaunchStatus.copiedDetailsOnly =>
        'Pickup & drop-off details copied for Bolt',
    };
    showAzaToast(context, message);
  }

  Future<void> _showPaymentPicker(BuildContext context) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AzaModalHeader(title: 'Payment method'),
            ...PaymentMethod.values.map((method) {
              final selected = _paymentMethod == method;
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
                  setState(() => _paymentMethod = method);
                  Navigator.of(ctx).pop();
                },
              );
            }),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showOrderConfirmedSheet(
    BuildContext context,
    MarketplaceOrder order,
    MarketplaceShop? shop,
    String fullAddress,
  ) async {
    await showAzaModalSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AzaDragHandle(),
              const SizedBox(height: 20),
              const AzaAnimatedCheckmark(size: 64),
              const SizedBox(height: 16),
              const Text(
                'Order sent to shop',
                style: AzaText.pageTitle,
              ),
              const SizedBox(height: 4),
              Text(
                '${order.shopName} · ${formatTzs(order.totalTzs)}',
                style: AzaText.rowSubtitle.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 20),
              Container(
                decoration: BoxDecoration(
                  color: MarketplaceTheme.surfaceSubtle,
                  borderRadius: BorderRadius.circular(AzaRadius.lg),
                  border: Border.all(color: MarketplaceTheme.hairline),
                ),
                child: Column(
                  children: [
                    AzaRow(
                      minHeight: 46,
                      title: 'Order reference',
                      trailingText: order.id,
                    ),
                    AzaRow(
                      minHeight: 46,
                      title: 'Fulfilment',
                      trailingText: order.fulfilment == FulfilmentType.delivery
                          ? 'Bolt Delivery'
                          : 'Shop Pickup',
                    ),
                    AzaRow(
                      minHeight: 46,
                      title: 'Payment',
                      trailingText: order.paymentMethod.label,
                      showDivider: false,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  if (order.fulfilment == FulfilmentType.delivery &&
                      shop != null) ...[
                    Expanded(
                      child: AzaSecondaryPillButton(
                        icon: Icons.open_in_new_rounded,
                        label: 'Open Bolt',
                        onPressed: () => _launchBoltApp(
                          ctx,
                          shop,
                          fullAddress,
                          orderId: order.id,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: AzaPrimaryPillButton(
                      label: 'Track order',
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              AzaOutlinedActionButton(
                height: 44,
                icon: Icons.receipt_long_rounded,
                label: 'View & download PDF receipt',
                onPressed: () {
                  Navigator.of(ctx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => OrderReceiptScreen(order: order),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context, MarketplaceState state) async {
    final cleanedPhone = _phoneCtrl.text.trim();
    final digitsOnly = cleanedPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.length < 9) {
      showAzaToast(
        context,
        state.isSwahili
            ? 'Weka namba sahihi ya simu ili kuendelea'
            : 'Enter a valid phone number for order updates',
        isError: true,
      );
      return;
    }

    final addr = state.activeAddress;
    final fullAddress = '${addr.street}, ${addr.area}';
    final primaryShop =
        state.cart.isNotEmpty ? state.shopById(state.cart.first.shopId) : null;

    setState(() => _submitting = true);
    try {
      final order = await state.submitOrder(
        fulfilment: _fulfilment,
        paymentMethod: _paymentMethod,
        customerPhone: cleanedPhone,
        deliveryAddress: fullAddress,
      );
      if (!context.mounted) return;
      await _showOrderConfirmedSheet(context, order, primaryShop, fullAddress);
      if (!context.mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!context.mounted) return;
      showAzaToast(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final items = state.cart;
    final addr = state.activeAddress;
    final fullAddress = '${addr.street}, ${addr.area}';
    final primaryShop =
        items.isNotEmpty ? state.shopById(items.first.shopId) : null;

    final subtotal = state.cartSubtotalTzs;
    final freeOver = primaryShop?.freeDeliveryOverTzs;
    final qualifiesFree = freeOver != null && subtotal >= freeOver;
    final deliveryFee = _fulfilment == FulfilmentType.pickup
        ? 0
        : (qualifiesFree ? 0 : (primaryShop?.deliveryFeeTzs ?? 2500));
    final total = subtotal + deliveryFee;

    return Scaffold(
      backgroundColor: MarketplaceTheme.canvas,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Kamilisha Oda' : 'Checkout',
            subtitle: primaryShop?.name,
            leading: AzaCircleButton(
              icon: Icons.arrow_back_rounded,
              onTap: () => Navigator.of(context).pop(false),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                AzaSectionHeader(
                  title: sw ? 'UTUMISHI' : 'FULFILMENT',
                  subtleBackground: true,
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                  child: AzaSegmentedControl<FulfilmentType>(
                    value: _fulfilment,
                    options: [
                      (
                        value: FulfilmentType.delivery,
                        label: sw ? 'Usafiri wa Bolt' : 'Bolt Delivery',
                      ),
                      (
                        value: FulfilmentType.pickup,
                        label: sw ? 'Chukua Dukani · Bure' : 'Shop Pickup · Free',
                      ),
                    ],
                    onChanged: (v) => setState(() => _fulfilment = v),
                  ),
                ),
                if (_fulfilment == FulfilmentType.delivery) ...[
                  AzaRow(
                    leading: const Icon(
                      Icons.location_on_outlined,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw ? 'Anuani ya uwasilishaji' : 'Delivery address',
                    subtitle: '${addr.label} · ${addr.street}',
                    trailing: Text(
                      sw ? 'Badilisha' : 'Change',
                      style: AzaText.label.copyWith(
                        color: MarketplaceTheme.accentBlue,
                      ),
                    ),
                    showChevron: true,
                    onTap: () => showAddressPickerSheet(context),
                  ),
                  if (primaryShop != null)
                    AzaRow(
                      leading: const Icon(
                        Icons.delivery_dining_outlined,
                        size: 20,
                        color: MarketplaceTheme.ink,
                      ),
                      title: 'Bolt Courier',
                      subtitle: '${primaryShop.name} → ${addr.label}',
                      trailing: Text(
                        'Open Bolt',
                        style: AzaText.label.copyWith(
                          color: MarketplaceTheme.accentBlue,
                        ),
                      ),
                      showChevron: true,
                      showDivider: false,
                      onTap: () =>
                          _launchBoltApp(context, primaryShop, fullAddress),
                    ),
                ] else if (primaryShop != null) ...[
                  AzaRow(
                    leading: const Icon(
                      AzaIcons.shop,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw ? 'Duka la kuchukulia' : 'Pickup shop',
                    subtitle: '${primaryShop.name} · ${primaryShop.address}',
                    showDivider: false,
                  ),
                ],

                AzaSectionHeader(
                  title: sw ? 'MALIPO NA MAWASILIANO' : 'PAYMENT & CONTACT',
                  subtleBackground: true,
                ),
                AzaRow(
                  leading: Icon(
                    _paymentMethod == PaymentMethod.card
                        ? Icons.credit_card_outlined
                        : _paymentMethod == PaymentMethod.cash
                            ? Icons.payments_outlined
                            : Icons.smartphone_rounded,
                    size: 20,
                    color: MarketplaceTheme.ink,
                  ),
                  title: sw ? 'Njia ya malipo' : 'Payment method',
                  subtitle: _paymentMethod.label,
                  trailing: Text(
                    sw ? 'Badilisha' : 'Change',
                    style: AzaText.label.copyWith(
                      color: MarketplaceTheme.accentBlue,
                    ),
                  ),
                  showChevron: true,
                  onTap: () => _showPaymentPicker(context),
                ),
                if (!state.isSignedIn)
                  AzaRow(
                    leading: const Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: MarketplaceTheme.ink,
                    ),
                    title: sw
                        ? 'Hifadhi oda kwenye akaunti'
                        : 'Save order to an account',
                    subtitle: sw
                        ? 'Ingia au fungua akaunti kwa sekunde chache'
                        : 'Sign in or create an account in seconds',
                    showChevron: true,
                    onTap: () async {
                      final ok = await openCustomerAuthScreen(
                        context,
                        initialMode: CustomerAuthMode.signIn,
                      );
                      if (ok && mounted) {
                        setState(() {
                          _phoneCtrl.text = state.customerPhone;
                          _paymentMethod = state.defaultPaymentMethod;
                        });
                      }
                    },
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  child: TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: AzaText.rowTitle.copyWith(fontSize: 14.5),
                    decoration: InputDecoration(
                      labelText: sw
                          ? 'Namba ya simu kwa taarifa za oda'
                          : 'Phone number for payment & updates',
                      prefixIcon: const Icon(Icons.phone_outlined, size: 18),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Pinned summary + Place Order CTA
          const Divider(
            height: 1,
            thickness: 1,
            color: MarketplaceTheme.divider,
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${sw ? 'Jumla ndogo' : 'Subtotal'} (${state.cartCount})',
                        style: AzaText.rowSubtitle,
                      ),
                      Text(formatTzs(subtotal), style: AzaText.rowSubtitle),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _fulfilment == FulfilmentType.delivery
                            ? (sw ? 'Makadirio ya usafiri' : 'Delivery estimate')
                            : (sw ? 'Chukua dukani' : 'Shop pickup'),
                        style: AzaText.rowSubtitle,
                      ),
                      Text(
                        deliveryFee == 0 ? 'Free' : formatTzs(deliveryFee),
                        style: AzaText.rowSubtitle.copyWith(
                          color: deliveryFee == 0
                              ? MarketplaceTheme.positiveFg
                              : MarketplaceTheme.subInk,
                          fontWeight: deliveryFee == 0
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(sw ? 'Jumla' : 'Total', style: AzaText.modalTitle),
                      Text(
                        formatTzs(total),
                        style: AzaText.kpiValue.copyWith(fontSize: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AzaPrimaryPillButton(
                    busy: _submitting,
                    label: sw
                        ? 'Tuma oda · ${formatTzs(total)}'
                        : 'Place order · ${formatTzs(total)}',
                    onPressed: (_submitting || items.isEmpty)
                        ? null
                        : () => _submit(context, state),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
