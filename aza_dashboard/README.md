# Aza Market (`aza_dashboard`) — Client-Facing Mobile App

Flutter mobile client (Android & iOS) for the **Customer Marketplace** connecting buyers to local shops powered by **Aza POS** (`../backend`).

## Mobile Features Built

- **4-Tab Mobile Navigation**: `Explore`, `Compare`, `Basket`, and `Orders`.
- **Location-First Shop Discovery**: Neighborhood picker (Dar es Salaam areas), nearby shop cards (distance, ETA, rating, Aza POS sync freshness), and dedicated `ShopStorefrontScreen`.
- **Like-for-Like Price Comparison & Interactive Trend Chart**: Bottom sheet comparing exact brand/size/packaging across participating shops plus a touch-scrubbable `CustomPainter` price history chart (`30D`, `90D`, `6M`, `ALL`).
- **Whole-Basket Comparison**: Compares 1-shop full-basket totals (including delivery threshold rules) against multi-shop splitting, with 1-tap basket switching.
- **Checkout & Tanzania Payments**: Pickup vs. Bolt Delivery toggle, itemized fee breakdown (`TZS 0` hidden platform fees), and Vodacom M-Pesa / Mixx / Airtel Money / Card / Cash selection.
- **5-Stage Order Timeline**: `Order Placed` → `Shop Confirmed` → `Payment Recorded` → `Bolt / Collection` → `Completed`.
- **Aza POS PHP Backend Integration**: Connects directly to `../backend/public` via `AzaPosApiClient` (`/api/health`, `/api/auth/login`, `/api/stores`, `/api/products`, `/api/profile`, `/api/checkout`).
- **Bilingual (`EN` / `SW`)**: Instant English & Kiswahili switching matching Aza POS.

## Running Locally With Aza POS Backend

1. Start the PHP backend from the repository root (`GreenLeaf/`):
   ```powershell
   php backend/bin/migrate.php
   php -S 127.0.0.1:8080 -t backend/public backend/public/index.php
   ```
2. Run the mobile app (Android emulator automatically uses `http://10.0.2.2:8080/api`):
   ```powershell
   cd aza_dashboard
   flutter run
   ```
   To point a physical phone at your PC's LAN IP:
   ```powershell
   flutter run --dart-define=AZA_API_URL=http://192.168.1.50:8080/api
   ```
3. Mapbox maps, geocoding, and directions require a token supplied at build time (never commit it):
   ```powershell
   flutter run --dart-define=MAPBOX_ACCESS_TOKEN=pk.your_token_here
   ```
   Without the token, the app still runs with offline fallback routes and labels.

## Research & Next Backend Extensions

- **Client UX Benchmarks**: Inspired by Wolt/Instacart (location-first shop discovery & delivery thresholds) and PriceRunner/idealo (strict SKU matching, total-cost comparison & interactive historical charts).
- **Bolt Delivery (Tanzania)**: Bolt operates Bolt Send and Bolt Food in Tanzania, but its courier/POS APIs require commercial partner onboarding (`integrator_id` + HMAC). Keep Bolt behind a backend delivery adapter supporting manual/partner-assisted dispatch first.
- **Akaunting REST API**: Laravel HTTP Basic Auth (`/api/contacts`, `/api/items`, `/api/documents`, `/api/revenues`); sync reconciled settlements/fees from the backend rather than duplicating POS inventory.
- **Tanzania Payments**: Use an aggregator (**Selcom**, **AzamPay**, **ClickPesa**, or **Pesapal**) for unified M-Pesa, Mixx/Tigo Pesa, Airtel Money, and HaloPesa STK push + async webhooks.
- **Planned `backend/` Additions**: Public `/api/marketplace/shops` & `/api/marketplace/products` discovery routes, `price_observations` history table, shop geo/opt-in columns, and pending/confirmed pre-payment order statuses in `OrderService.php`.
