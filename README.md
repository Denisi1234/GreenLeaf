<div align="center">

<img src="assets/images/app_logo.png" width="92" height="92" alt="Aza POS Logo" />

# Aza POS

**Offline-First Point of Sale & Business Management Platform**

*Built for retail shops, supermarkets, pharmacies, and growing merchants — fast checkout, real-time inventory, credit ledgers, accounting, and 60+ reports in English & Kiswahili.*

<p>
  <img src="https://img.shields.io/badge/Flutter-3.41-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter 3.41" />
  <img src="https://img.shields.io/badge/Dart-3.11+-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart 3.11+" />
  <img src="https://img.shields.io/badge/SQLite-WAL%20Offline--First-003B57?style=for-the-badge&logo=sqlite&logoColor=white" alt="SQLite Offline-First" />
  <img src="https://img.shields.io/badge/Backend-PHP%20%2F%20MySQL-777BB4?style=for-the-badge&logo=php&logoColor=white" alt="PHP MySQL Backend" />
  <img src="https://img.shields.io/badge/Android-com.azapos.app-3DDC84?style=for-the-badge&logo=android&logoColor=white" alt="Android Package" />
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20SW-22B8C4?style=for-the-badge" alt="English and Swahili" />
  <img src="https://img.shields.io/badge/License-MIT-047857?style=for-the-badge" alt="MIT License" />
</p>

<p>
  <a href="#core-features">Features</a> •
  <a href="#architecture">Architecture</a> •
  <a href="#data-durability--reliability">Durability</a> •
  <a href="#design-system">Design System</a> •
  <a href="#project-structure">Structure</a> •
  <a href="#getting-started">Getting Started</a> •
  <a href="#android-release-builds">Release Builds</a>
</p>

</div>

---

## Core Features

| Module | Capabilities |
| :--- | :--- |
| **Sales & Checkout** | Fast counter POS supporting whole & fractional/measured units (`kg`, `L`, `m`, `pcs`), barcode scanning, split payments, line discounts, held/suspended sales, and Bluetooth ESC/POS thermal or PDF/WhatsApp receipts. |
| **Inventory & Products** | Stock tracking, bulk packs, expiry dates, product imagery, CSV bulk import/export, cost & margin tracking, and low-stock indicators. |
| **Customers & Credit Ledger** | Customer directory, credit sales, debt aging, printable statements, and partial/full debt repayments. |
| **Suppliers & Receiving** | Supplier directory, purchase receiving drafts, multi-line stock intake, and automatic stock cost updates. |
| **Cash Register & Expenses** | Shift open/close reconciliation, cash-in/cash-out movements, variance tracking, and categorized business expenses. |
| **Accounting Engine** | Double-entry chart of accounts, journal entries, fixed assets registry, and bank statement reconciliation. |
| **Reports & Analytics** | 60+ detailed, summary, graphical, accounting, and multi-store reports with PDF/CSV export and daily SMS summaries. |
| **Multi-Store & Staff** | Role-based staff permissions, multi-branch switching, and full **English (`en`)** + **Kiswahili (`sw`)** localization. |

---

## Architecture

Aza POS follows an **offline-first hybrid architecture**. All writes commit locally to SQLite first for zero-latency POS operation, while background sync pushes queued mutations to the optional PHP/MySQL backend.

```mermaid
flowchart LR
    UI["Flutter UI (Mobile & Desktop)"]
    SVC["Domain Services<br/>Auth • Sales • Inventory • Accounting"]
    STORE["PosLocalStore<br/>ChangeNotifier + Lifecycle Observer"]
    DB[("Local SQLite<br/>WAL + synchronous=FULL")]
    OUTBOX["Persistent sync_outbox<br/>+ Atomic JSON Auto-Backup"]
    API["Modular PHP REST API<br/>MySQL Cloud Sync"]

    UI --> SVC
    SVC --> STORE
    STORE --> DB
    STORE --> OUTBOX
    OUTBOX <--> API
```

### Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Client Framework** | Flutter `>=3.41.0 <4.0.0` · Dart `>=3.11.0 <4.0.0` |
| **State Management** | `provider` with selective domain-scoped services |
| **Local Persistence** | `sqflite` (SQLite WAL mode) · `AndroidKeyStore` AES-GCM token vault |
| **Hardware & Media** | Google ML Kit Code Scanner · Bluetooth SPP ESC/POS Thermal Printing · `pdf` & `printing` |
| **Cloud Backend** | Modular PHP (`backend/src/Api.php` router + focused domain services) · MySQL |
| **Localization** | Custom `.arb` catalog pipeline (`lib/l10n/arb/app_en.arb`, `app_sw.arb`) |

---

## Data Durability & Reliability

Designed so merchants **never lose sales or inventory records**, even during power cuts, app kills, or unstable mobile networks:

- **ACID SQLite Configuration**: Opens with `PRAGMA journal_mode = WAL`, `PRAGMA synchronous = FULL`, and `PRAGMA foreign_keys = ON`.
- **Outbox-Protected Sync**: Pending local mutations are stored in a persistent `sync_outbox`. Cloud pulls are guarded while unresolved outbox items exist, and empty server responses never wipe local tables.
- **Lifecycle Auto-Flush & Atomic Backups**: `WidgetsBindingObserver` automatically flushes pending writes on app pause/background and maintains an atomic local JSON snapshot (`azapos_autobackup_latest.json`).
- **Crash-Safe Startup**: Non-critical plugins (local notifications & Android 13+ permission prompts) initialize after the first rendered frame with defensive error handling, and database boot errors surface a clean recovery screen rather than crashing.

### Crash Resilience

The app has five independent safety layers so a single failure cannot kill an active till:

1. **`runZonedGuarded` root zone** (`lib/main.dart`) catches unawaited futures, timers, plugin callbacks and isolates.
2. **`FlutterError.onError`** and **`PlatformDispatcher.onError`** (`lib/service/app_crash_reporter.dart`) log framework and engine errors; background errors return `true` in release so the process keeps running.
3. **`ErrorWidget.builder`** replaces the red error screen with a monochrome recovery card in release builds.
4. **Boot fail-safe** renders `BootFailureApp` if the widget tree cannot start, instead of a blank window.
5. **Rotating local crash log** (`azapos_crash_log.txt`, capped at 64 KB) survives restarts and is exportable via **Settings → Data → Export diagnostic log**.

`test/crash_resilience_test.dart` verifies the fallback UI, unavailable-disk writes and burst-failure bounding.

---

## Design System

The Flutter app uses a single register interface from startup through checkout, receipts, inventory, and settings. Phones use bottom navigation. Wide registers have a sidebar and a persistent sale ticket. Shared controls, colors, and bundled typography live in [the design components](lib/square_pos/core).

---

## Project Structure

```text
GreenLeaf/
├── android/                  # Android config (com.azapos.app, prod/dev flavors, Kotlin channels)
│   └── app/src/main/kotlin/  # Native bridges: Bluetooth thermal printer, ML Kit scanner, Keystore
├── assets/                   # Aza logo, bundled Roboto fonts, and onboarding photography
├── backend/                  # Modular PHP/MySQL REST API + backend test suite
│   ├── src/                  # Api.php router, AuthService, OrderService, ResourceRepository, etc.
│   └── tests/                # PHP integration tests (php backend/tests/api_test.php)
├── lib/
│   ├── database/             # SQLite schemas, migrations, WAL config, accounting/sales/supplier DBs
│   ├── l10n/                 # English & Kiswahili .arb sources + generated Dart catalogs
│   ├── service/              # PosLocalStore, hybrid cloud sync, outbox, notifications, domain services
│   ├── ui/                   # Domain models, report data, and view models
│   └── utils/                # Currency, date, and measurement quantity formatters
├── test/                     # Flutter unit & widget tests (POS, accounting, reports, measurement sales)
└── tool/                     # Localization code generator (generate_l10n.dart)
```

---

## Getting Started

### Prerequisites

- **Flutter SDK**: `>=3.41.0 <4.0.0`
- **Dart SDK**: `>=3.3.0 <4.0.0`
- **Android Toolchain**: Android SDK & JDK 17
- **Backend (optional)**: PHP 8.x & MySQL for cloud sync

### Local Development

```bash
# 1. Install dependencies
flutter pub get

# 2. Run on a connected device or emulator (dev flavor)
flutter run --flavor dev

# 3. Static analysis & test suite
flutter analyze
flutter test
```

### Localization & Backend Verification

```bash
# Regenerate English & Kiswahili localization catalogs after editing lib/l10n/arb/*.arb
dart run tool/generate_l10n.dart

# Run PHP backend integration tests
php backend/tests/api_test.php
```

---

## Android Release Builds

Before publishing to Google Play, configure your release keystore in `android/key.properties` *(kept out of version control)*.

```bash
# Universal APK (bundles armeabi-v7a, arm64-v8a & x86_64 for direct installs on any Android device)
flutter build apk --release --flavor prod

# Google Play App Bundle (.aab)
flutter build appbundle --release --flavor prod
```

> **Distribution Tip**: Avoid sharing a single `--split-per-abi` APK with end users, as each split only installs on one CPU architecture. Use the **universal APK** for direct sideloading and the **`.aab` bundle** for Google Play.

> Release builds now **fail fast** when `android/key.properties` is missing, so a debug-signed build can never be published by accident (`validateReleaseSigning` in `android/app/build.gradle`).

---

## CI/CD

GitHub Actions pipelines live in `.github/workflows/`. All jobs pin Flutter `3.41.9` and Java 17.

| Workflow | Trigger | What it does |
| :--- | :--- | :--- |
| `ci.yml` | Push to `main`/`develop`, PR, manual | `flutter analyze`, full `flutter test` with coverage, PHP lint + 3 backend suites, Android debug build |
| `release-android.yml` | Tag `v*`, manual | Signed universal APK + Play AAB, signature verification, artifact upload, GitHub Release, optional Play upload |
| `deploy-backend.yml` | Tag `backend-v*`, manual | FTPS upload of `backend/` to cPanel, preserving server `.env`, `storage/` and `tests/` |

### Required repository secrets

**Android release** (`release-android.yml`):

| Secret | Purpose |
| :--- | :--- |
| `ANDROID_KEYSTORE_BASE64` | `base64` of `android/app/upload-keystore.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore store password |
| `ANDROID_KEY_PASSWORD` | Key password |
| `ANDROID_KEY_ALIAS` | Key alias (usually `upload`) |
| `PLAY_SERVICE_ACCOUNT_JSON` | Google Play service-account JSON (optional) |

**Backend deploy** (`deploy-backend.yml`):

| Secret | Purpose |
| :--- | :--- |
| `FTP_SERVER` | cPanel host, e.g. `ftp.azagroup.co.tz` |
| `FTP_USERNAME` | cPanel FTP user |
| `FTP_PASSWORD` | cPanel FTP password |
| `FTP_SERVER_DIR` | Target API directory, e.g. `/api.azagroup.co.tz/` |

Enable the Play upload by creating the repository **variable** `PUBLISH_TO_PLAY=true`. Keep `.env`, keystores and passwords out of Git — they are git-ignored and consumed as secrets only.

### Cutting a release

```bash
git tag v1.0.1
git push origin v1.0.1
```

The release workflow reads the version from `pubspec.yaml` (`1.0.1+6`); override it with the `build_name` / `build_number` workflow inputs when needed.

> **Backend alternative**: The repository's `.cpanel.yml` can also deploy on Git push through cPanel's *Git Version Control*. Use either that or `deploy-backend.yml`, not both.

---

## License

Distributed under the **MIT License**.
