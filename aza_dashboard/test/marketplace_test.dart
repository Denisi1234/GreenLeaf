import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:aza_dashboard/data/marketplace_seed.dart';
import 'package:aza_dashboard/main.dart';
import 'package:aza_dashboard/models/marketplace_models.dart';
import 'package:aza_dashboard/screens/order_receipt_screen.dart';
import 'package:aza_dashboard/services/aza_pos_api_client.dart';
import 'package:aza_dashboard/services/receipt_pdf_service.dart';
import 'package:aza_dashboard/state/marketplace_state.dart';
import 'package:aza_dashboard/widgets/aza_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Whole-basket comparison ranks complete shops and computes split total', () {
    final state = MarketplaceState();
    final korie = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final milk = seedProducts.firstWhere((p) => p.id == 'prod-tanga-fresh-500ml');

    final korieListing =
        seedListings.firstWhere((l) => l.productId == korie.id && l.shopId == 'shop-mwenge-mart');
    final milkListing =
        seedListings.firstWhere((l) => l.productId == milk.id && l.shopId == 'shop-kinondoni-duka');

    state.addToCart(korieListing, korie);
    state.addToCart(milkListing, milk);

    final comparison = state.compareBasket(FulfilmentType.pickup);
    expect(comparison.shopOptions.isNotEmpty, isTrue);

    final completeShops =
        comparison.shopOptions.where((o) => o.allItemsAvailable).toList();
    expect(completeShops.length, 3);

    final kariakoo = comparison.shopOptions
        .firstWhere((o) => o.shop.id == 'shop-kariakoo-wholesale');
    expect(kariakoo.allItemsAvailable, isFalse);
    expect(kariakoo.missingItems.length, 1);
  });

  testWidgets('AzaMarketApp renders 5-tab consumer app with zero developer UI',
      (WidgetTester tester) async {
    final state = MarketplaceState();
    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('Location'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Shops'), findsOneWidget);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Orders'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);

    // Confirm no developer config text appears anywhere on Account
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(find.textContaining('PHP Backend'), findsNothing);
    expect(find.textContaining('10.0.2.2'), findsNothing);

    // Open Shops tab -> tap GreenLeaf Mini Mart -> add item -> View Basket appears
    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();

    final shopFinder = find.text('GreenLeaf Mini Mart').first;
    await tester.ensureVisible(shopFinder);
    await tester.pumpAndSettle();
    await tester.tap(shopFinder);
    await tester.pumpAndSettle();

    expect(find.textContaining('Refined Cooking Oil'), findsWidgets);
    final addFinder = find.byIcon(Icons.add).first;
    await tester.ensureVisible(addFinder);
    await tester.pumpAndSettle();
    await tester.tap(addFinder);
    await tester.pumpAndSettle();

    expect(find.textContaining('View Basket'), findsOneWidget);

    // Open rebuilt Aza POS-style Checkout Bottom Sheet from FloatingCartBar
    await tester.tap(find.textContaining('View Basket'));
    await tester.pumpAndSettle();

    expect(find.text('Current basket (1)'), findsOneWidget);
    expect(find.text('Compare whole basket across shops'), findsOneWidget);
    expect(find.textContaining('Checkout ·'), findsOneWidget);

    // Close checkout sheet via AzaModalHeader close circle button
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();

    // Tap product row to open rebuilt ItemDetailSheet and verify clean layout
    final productFinder = find.textContaining('Refined Cooking Oil').first;
    await tester.ensureVisible(productFinder);
    await tester.pumpAndSettle();
    await tester.tap(productFinder);
    await tester.pumpAndSettle();

    expect(find.text('Available At'), findsOneWidget);
    expect(find.text('Item quantity'), findsOneWidget);
    expect(find.textContaining('Add to cart'), findsOneWidget);
  });

  testWidgets('Shops Mapbox view and Orders Mapbox route render cleanly',
      (WidgetTester tester) async {
    final state = MarketplaceState();
    final korie = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final listing = seedListings.firstWhere(
      (l) => l.productId == korie.id && l.shopId == 'shop-mwenge-mart',
    );
    state.addToCart(listing, korie);
    await state.submitOrder(
      fulfilment: FulfilmentType.delivery,
      paymentMethod: PaymentMethod.mpesa,
      customerPhone: '+255712000111',
      deliveryAddress: 'House 18, Mwai Kibaki Rd, Mikocheni',
    );

    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    // Open Shops -> toggle Mapbox nearby-shops map
    await tester.tap(find.text('Shops'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.map_outlined).last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Mapbox'), findsOneWidget);

    // Open Orders -> verify real Mapbox route map renders for active delivery
    await tester.tap(find.text('Orders'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('Mapbox'), findsWidgets);
    expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
  });

  testWidgets('First-launch welcome prompts Allow location cleanly without area or map walls',
      (WidgetTester tester) async {
    final state = MarketplaceState(initialWelcomeComplete: false);
    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    expect(find.text('Aza Market'), findsOneWidget);
    expect(find.text('Shop nearby stores'), findsOneWidget);
    expect(find.text('Allow location'), findsOneWidget);
    expect(find.text('Not now'), findsOneWidget);
    // No forced hardcoded areas or map selection on onboarding
    expect(find.text('Kariakoo'), findsNothing);
    expect(find.text('Sinza'), findsNothing);
    expect(find.text('Pick on map'), findsNothing);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(find.text('Location'), findsOneWidget);
    expect(state.hasCompletedWelcome, isTrue);
  });

  test('Shopping list comparator, price alerts, barcode lookup & reviews work cleanly', () {
    final state = MarketplaceState();

    // English + Swahili shopping list parsing & comparison
    final cmp = state.compareShoppingList(
      '2x Mafuta, Azam sembe, Sukari, Tanga Fresh maziwa',
      FulfilmentType.delivery,
    );
    expect(cmp.matched.length, 4);
    expect(cmp.matched.first.quantity, 2);
    expect(cmp.shopOptions.isNotEmpty, isTrue);
    expect(cmp.splitBestTotalTzs, greaterThan(0));

    // Barcode / code lookup & market stats
    final oil = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final found = state.findProductByBarcodeOrCode(oil.barcode ?? 'KORE-1L');
    expect(found?.id, oil.id);
    final stats = state.marketPriceStats(oil.id);
    expect(stats, isNotNull);
    expect(stats!.minTzs <= stats.avgTzs && stats.avgTzs <= stats.maxTzs, isTrue);

    // Price alert & verified review
    state.setPriceAlert(product: oil, targetPriceTzs: 4400);
    expect(state.alertForProduct(oil.id)?.targetPriceTzs, 4400);
    state.removePriceAlert(oil.id);
    expect(state.alertForProduct(oil.id), isNull);

    state.submitShopReview(
      shopId: 'shop-mwenge-mart',
      orderId: 'MKT-1001',
      rating: 5,
      comment: 'Fast and accurate packing',
    );
    expect(state.reviewForOrder('MKT-1001')?.rating, 5);
  });

  testWidgets('Aza POS format PDF receipt generates valid %PDF bytes and renders cleanly',
      (WidgetTester tester) async {
    final state = MarketplaceState();
    final korie = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final listing = seedListings.firstWhere(
      (l) => l.productId == korie.id && l.shopId == 'shop-mwenge-mart',
    );
    state.addToCart(listing, korie);
    final order = await state.submitOrder(
      fulfilment: FulfilmentType.delivery,
      paymentMethod: PaymentMethod.mpesa,
      customerPhone: '+255712000111',
      deliveryAddress: 'House 18, Mwai Kibaki Rd, Mikocheni',
    );
    final shop = state.shopById(order.shopId);

    // 1. Verify downloadable Aza POS PDF bytes start with standard %PDF- header
    final pdfBytes = await MarketplaceReceiptPdfService.buildReceiptBytes(
      order: order,
      shop: shop,
      customerName: state.customerName,
    );
    expect(pdfBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
    expect(
      MarketplaceReceiptPdfService.fileNameFor(order),
      'Aza_Receipt_${order.id}.pdf',
    );

    // 2. Verify in-app Aza Receipt Preview renders with download & share actions
    await tester.pumpWidget(
      ChangeNotifierProvider<MarketplaceState>.value(
        value: state,
        child: MaterialApp(home: OrderReceiptScreen(order: order)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('RECEIPT'), findsOneWidget);
    expect(find.text(order.shopName), findsOneWidget);
    expect(find.text('Download PDF Receipt'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
  });

  testWidgets('Account Privacy & Terms sheet and Home active order tracker render cleanly',
      (WidgetTester tester) async {
    final state = MarketplaceState();
    final korie = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final listing = seedListings.firstWhere(
      (l) => l.productId == korie.id && l.shopId == 'shop-mwenge-mart',
    );
    state.addToCart(listing, korie);
    await state.submitOrder(
      fulfilment: FulfilmentType.delivery,
      paymentMethod: PaymentMethod.mpesa,
      customerPhone: '+255712000111',
      deliveryAddress: 'House 18, Mwai Kibaki Rd, Mikocheni',
    );

    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    // Active order tracker pill appears cleanly on Home
    expect(find.text('Track'), findsOneWidget);

    // Open Account -> scroll to & open Privacy & Terms publishing sheet
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();

    final privacyRow = find.text('Privacy & Terms');
    await tester.scrollUntilVisible(
      privacyRow,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(privacyRow);
    await tester.pumpAndSettle();

    expect(find.text('Location privacy'), findsOneWidget);
    expect(find.text('Courier delivery via Bolt'), findsOneWidget);
  });

  testWidgets(
      'Minimal-first supporting screens open cleanly from Basket, Orders, Product, and Account',
      (WidgetTester tester) async {
    final state = MarketplaceState();
    final korie = seedProducts.firstWhere((p) => p.id == 'prod-korie-1l');
    final listing = seedListings.firstWhere(
      (l) => l.productId == korie.id && l.shopId == 'shop-mwenge-mart',
    );
    state.addToCart(listing, korie);
    await state.submitOrder(
      fulfilment: FulfilmentType.delivery,
      paymentMethod: PaymentMethod.mpesa,
      customerPhone: '+255712000111',
      deliveryAddress: 'House 18, Mwai Kibaki Rd, Mikocheni',
    );
    // Add one item back to cart so Cart tab can push CheckoutConfirmScreen
    state.addToCart(listing, korie);

    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    // 1. Cart review -> CheckoutConfirmScreen
    await tester.tap(find.text('Cart'));
    await tester.pumpAndSettle();
    expect(find.text('Current basket (1)'), findsOneWidget);
    expect(find.text('Bolt Delivery'), findsNothing);
    await tester.tap(find.textContaining('Checkout ·'));
    await tester.pumpAndSettle();
    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('Bolt Delivery'), findsOneWidget);
    expect(find.textContaining('Place order ·'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    // 2. Account -> ShoppingToolsScreen
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping Tools'));
    await tester.pumpAndSettle();
    expect(find.text('Shopping List Comparator'), findsOneWidget);
    expect(find.textContaining('PRICE ALERTS'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
    await tester.pumpAndSettle();

    // 3. Orders list -> OrderDetailScreen
    await tester.tap(find.text('Orders'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final orderCardFooter = find.textContaining('Track & receipt').first;
    await tester.ensureVisible(orderCardFooter);
    await tester.pump();
    await tester.tap(orderCardFooter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('STATUS'), findsOneWidget);
    expect(find.text('Reorder items'), findsOneWidget);
  });

  testWidgets(
      'Real Create Account, Sign In, remote order sync, and Sign Out work end-to-end',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final hitPaths = <String>[];
    final mockHttp = MockClient((http.Request req) async {
      hitPaths.add('${req.method} ${req.url.path}');
      if (req.url.path.endsWith('/marketplace/auth/register')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <String, dynamic>{
              'token': 'tok-reg-1234567890',
              'expires_at': 1999999999,
              'customer': <String, dynamic>{
                'id': 'cust-001',
                'name': body['name'],
                'phone': '255765112233',
                'default_payment_method': 'mpesa',
                'addresses': body['addresses'] ?? const [],
                'favorites': body['favorites'] ??
                    <String, dynamic>{'shops': [], 'products': []},
              },
            },
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/marketplace/auth/login')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <String, dynamic>{
              'token': 'tok-login-9876543210',
              'expires_at': 1999999999,
              'customer': <String, dynamic>{
                'id': 'cust-001',
                'name': 'Baraka Nyerere',
                'phone': '255765112233',
                'default_payment_method': 'card',
                'addresses': const [],
                'favorites': <String, dynamic>{
                  'shops': ['shop-mwenge-mart'],
                  'products': ['prod-korie-1l'],
                },
              },
            },
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/marketplace/customer/orders')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <String, dynamic>{
              'orders': <Map<String, dynamic>>[
                <String, dynamic>{
                  'id': 'MKT-CLOUD-77',
                  'store_id': 'shop-mwenge-mart',
                  'store_name': 'GreenLeaf Mini Mart',
                  'customer_phone': '255765112233',
                  'customer_name': 'Baraka Nyerere',
                  'fulfilment': 'pickup',
                  'payment_method': 'Card',
                  'status': 'confirmed',
                  'subtotal_tzs': 4500,
                  'delivery_fee_tzs': 0,
                  'total_tzs': 4500,
                  'items': <Map<String, dynamic>>[
                    <String, dynamic>{
                      'code': 'KORE-1L',
                      'name': 'Refined Cooking Oil',
                      'qty': 1,
                      'price_tzs': 4500,
                    },
                  ],
                  'created_at': '2026-12-18T10:00:00Z',
                },
              ],
            },
          }),
          200,
        );
      }
      if (req.url.path.endsWith('/marketplace/auth/logout')) {
        return http.Response(
          jsonEncode(<String, dynamic>{
            'data': <String, dynamic>{'logged_out': true},
          }),
          200,
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{'data': const <String, dynamic>{}}),
        200,
      );
    });

    final state = MarketplaceState(
      apiClient: AzaPosApiClient(httpClient: mockHttp),
    );
    await tester.pumpWidget(AzaMarketApp(state: state));
    await tester.pumpAndSettle();

    // Open Account tab -> tap Create account
    await tester.tap(find.text('Account'));
    await tester.pumpAndSettle();
    expect(state.isSignedIn, isFalse);
    expect(find.text('Sign in or create an account'), findsOneWidget);

    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('auth-name')),
      'Baraka Nyerere',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('auth-phone')),
      '0765 112 233',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('auth-password')),
      'BarakaStrong#2026',
    );
    await tester.pumpAndSettle();

    // Verify live password strength meter shows Strong
    expect(find.text('Strong'), findsOneWidget);

    final createBtn =
        find.widgetWithText(AzaPrimaryPillButton, 'Create account');
    await tester.ensureVisible(createBtn);
    await tester.pumpAndSettle();
    await tester.tap(createBtn);
    await tester.pumpAndSettle();

    expect(state.isSignedIn, isTrue);
    expect(state.customerName, 'Baraka Nyerere');
    expect(find.text('Baraka Nyerere'), findsOneWidget);
    expect(find.text('+255 765 112 233'), findsOneWidget);

    final changePwRow = find.text('Change password');
    await tester.scrollUntilVisible(
      changePwRow,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(changePwRow, findsOneWidget);

    // Sign out -> confirm sheet -> returns to guest state & revokes token
    final signOutBtn = find.text('Sign out');
    await tester.scrollUntilVisible(
      signOutBtn,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(signOutBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();

    expect(state.isSignedIn, isFalse);

    // Sign back in via POST /marketplace/auth/login & verify remote order syncs
    final signInCta = find.text('Sign in');
    await tester.scrollUntilVisible(
      signInCta,
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(signInCta);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('auth-phone')),
      '0765112233',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('auth-password')),
      'BarakaStrong#2026',
    );
    final signInSubmit = find.widgetWithText(AzaPrimaryPillButton, 'Sign in');
    await tester.ensureVisible(signInSubmit);
    await tester.pumpAndSettle();
    await tester.tap(signInSubmit);
    await tester.pumpAndSettle();

    expect(state.isSignedIn, isTrue);
    expect(state.defaultPaymentMethod, PaymentMethod.card);
    expect(state.orders.any((o) => o.id == 'MKT-CLOUD-77'), isTrue);
    expect(
      hitPaths.any((p) => p.contains('/marketplace/auth/register')),
      isTrue,
    );
    expect(
      hitPaths.any((p) => p.contains('/marketplace/auth/login')),
      isTrue,
    );
    expect(
      hitPaths.any((p) => p.contains('/marketplace/auth/logout')),
      isTrue,
    );
  });
}
