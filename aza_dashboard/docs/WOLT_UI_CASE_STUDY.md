# Wolt UI/UX Case Study & Complete Architecture for `aza_dashboard`

This project adopts **Wolt** as the single canonical client-facing UI reference, adapted for the **Aza Market** (Aza POS + Akaunting + Tanzania mobile money + Bolt) ecosystem.

## 1. Why Wolt Fits Aza Market
- **Local multi-shop discovery first:** Customers open the app to see nearby participating shops (groceries, mini-marts, pharmacies, wholesale depots) sorted by distance, ETA, rating, and delivery fee.
- **Frictionless storefront browsing:** Sticky category tabs (`SliverPersistentHeader`) + 2-column grocery grids with instant inline `+` / `-` steppers keep customers moving without page reloads.
- **Context-preserving overlays:** Address switching, item details/customizations, substitution preferences, and checkout all slide up smoothly as bottom sheets, anchored by a signature **Floating View-Basket Bar**.
- **Anxiety-free post-purchase tracking:** Live vector route map + dynamic ETA card + milestone timeline + courier/shop contact actions.
- **Aza Market Differentiator:** Layered natively onto Wolt's clean flow are **strict like-for-like Price Comparison**, **interactive Price History Charts**, and **Whole-Basket Comparison** across shops.

## 2. Design Tokens (Base-4 / Base-8 Grid)
- **Primary Brand:** `#047857` (Aza Emerald) with `#064E3B` deep forest and `#ECFDF5` soft tint.
- **Surfaces:** `#F8FAF9` warm canvas, `#FFFFFF` elevated cards, `#F1F5F3` muted pills/inputs.
- **Radii:** `12px` pills/buttons, `16px` product cards, `20px` shop cards, `24px` modal sheets.
- **Spacing:** `4 / 8 / 12 / 16 / 20 / 24` px rhythm.
- **Typography:** High-contrast `w800` titles and tabular `TZS` prices paired with `w500` `11–13sp` metadata.

## 3. Complete Screen Inventory
1. **5-Tab Shell (`MainShell`)**: `Discovery`, `Stores`, `Compare`, `Search`, `Profile`.
2. **Address Picker Bottom Sheet (`AddressPickerSheet`)**: Saved addresses & Dar es Salaam neighborhoods.
3. **Discovery Home (`DiscoveryScreen`)**: Address header, vertical category rails, "Fastest near you" / "Best price drops" horizontal carousels, and nearby shop venue cards.
4. **Stores Directory (`StoresScreen`)**: Filterable full list of participating Aza POS shops (`Open now`, `Free delivery`, `Lowest prices`).
5. **Shop Storefront (`ShopStorefrontScreen`)**: Collapsible hero `SliverAppBar`, sticky category tab bar, in-store search, 2-column grocery grid with inline steppers, and floating **View Basket** bar.
6. **Item Detail & Price Intelligence Sheet (`ItemDetailSheet`)**: Product hero, interactive `PriceHistoryChart`, cross-shop price comparison list, substitution preference (`Best match` / `Contact me` / `Refund`), item note, and sticky **`Add to basket · TZS ...`** CTA.
7. **Whole-Basket & Cart Checkout Sheet (`CartCheckoutSheet`)**: Free-delivery progress meter, single-shop vs split-shop basket comparison trigger, quick-add upsell carousel, Pickup vs Bolt Delivery, M-Pesa/Mixx/Airtel/Card/Cash selector, and transparent itemized breakdown.
8. **Live Order Tracking (`OrderTrackingScreen`)**: Stylized vector route map (`CustomPainter`), dynamic ETA banner, 5-stage milestone progress, courier/shop contact actions, and itemized receipt.
9. **Search Tab (`SearchScreen`)**: Trending Tanzania staples chips + instant unified results across shops and canonical products.
10. **Profile & Aza POS Hub (`ProfileScreen`)**: Customer profile, saved addresses, active/past orders, payment methods, EN/SW language toggle, and live Aza POS PHP backend connection.
