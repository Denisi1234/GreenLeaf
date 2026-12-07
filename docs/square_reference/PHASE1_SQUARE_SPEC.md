# Phase 1 — Square POS Mobile Reference Vault, Visual/Icon Spec & Deletion Manifest

## 1. Captured Reference Screenshots (`docs/square_reference/`)
Captured from real production Square POS Mobile screens (Apple App Store `id335393788`, Square Retail POS `id1200091899`, Google Play, Square Support Center, and `squareup.com`).

## 2. Locked 2025–2026 Square POS Mobile Monochrome Spec
- **Canvas & Surfaces:** Pure `#FFFFFF` canvas, `#F7F7F7` gutters/status bar, `#F2F2F2` / `#EFEFEF` soft circular/pill controls and search fields, `1px #EBEBEB` / `#EFEFEF` hairlines, **zero drop shadows**.
- **Primary CTAs:** Solid pure black `#000000` full pills (`height: 52px`, `StadiumBorder`), white `15.5px` semibold Inter text (`Charge TSh XX,XXX`, `Tender`, `New Sale`, `Save`).
- **Secondary Controls:** `#EFEFEF` full pills (`Review sale (3)` with dark circular badge, `Save basket`, `No Receipt`) and `38px` circular `#F2F2F2` header buttons (`×`, `←`, `🔍`, filter).
- **Outlined Actions:** `46px` `#FFFFFF` with `1px #DCDCDC` border and `6px` radius (`+ Note`, `Issue refund`, `New receipt`).
- **Typography:** `Inter` geometric sans with `FontFeature.tabularFigures()` on every monetary & stock figure (`40px w700` Keypad/Tender total, `22px w700` Page Title, `16px w600` Modal Title, `15px w500/w600` Rows, `13px` Subtitles, `11px w600` uppercase section labels).
- **Exact Bottom Nav Icons (`56px`, `#FFFFFF`, `1px #E5E5E5` top border, active `#111111` / inactive `#707070`):**
  1. `Checkout` — 4-square grid (`Icons.grid_view_outlined` / `rounded`)
  2. `Transactions` — opposing arrows `⇄` (`Icons.swap_horiz_rounded`)
  3. `Items` — price tag (`Icons.local_offer_outlined` / `rounded`)
  4. `Reports` — bar chart (`Icons.bar_chart_outlined` / `rounded`)
  5. `More` — 3-line menu `≡` (`Icons.menu_rounded`)

## 3. Legacy `lib/ui/` Keep vs. Delete Manifest (200 Files Audited)
### Keep (Pure Logic, Models, Services, ViewModels — ~30 files)
- `lib/ui/models/*` (`capability.dart`, `customer_data.dart`, `product_item.dart`)
- `lib/ui/business_category_config.dart`, `lib/ui/widgets/capability_provider.dart`, `lib/ui/widgets/app_image.dart`
- `lib/ui/home/widgets/sales_dashboard_view_model.dart`
- `lib/ui/payment/payment_view_model.dart`, `lib/ui/payment/widgets/register_models.dart`
- `lib/ui/products/inventory_product_item.dart`, `lib/ui/products/widgets/add_product_controller.dart`, `lib/ui/products/widgets/product_csv_service.dart`
- `lib/ui/receipt/receipt_document.dart`, `lib/ui/receipt/receipt_pdf_service.dart`
- `lib/ui/reports/models/*`, `lib/ui/reports/data/*`, `lib/ui/reports/services/*`, `pos_report_catalog.dart`, `pos_report_data.dart`, `report_export_service.dart`
- `lib/ui/more/widgets/*_models.dart`, `*_export_service.dart`
- `lib/ui/accounting/widgets/reconciliation_models.dart`, `lib/ui/audit/audit_export_service.dart`

### Retire & Delete in Phase 10 (~170 Legacy UI Files)
Every legacy screen, card, drawer, glow, theme preset, KPI box, and wrapper under `lib/ui/` (including `backdrop_glow.dart`, `onboarding_illustrations.dart`, `product_art.dart`, `market_app_drawer.dart`, `drawer_menu_button.dart`, `theme_selection_page.dart`, `workspace_widgets.dart`, `market_shared_widgets.dart`, `market_page_header.dart`, `header_action_button.dart`, `dashboard_cards.dart`, `inventory_kpi_metrics.dart`, `product_filter_bar.dart`, `payment_cart_panel.dart`, `payment_customer_selector.dart`, `payment_totals_summary_panel.dart`, `customer_hero_card.dart`, `expense_kpi_metrics.dart`, `staff_kpi_metrics.dart`, `store_kpi_metrics.dart`, `register_kpi_metrics.dart`, `tax_overview_kpi_metrics.dart`, `bank_reconciliation_kpi_metrics.dart`, `fixed_assets_kpi_metrics.dart`, `trial_balance_kpi_metrics.dart`, `rate_app_dialog.dart`, `app_theme.dart`, `app_theme_palette.dart`, `app_design.dart`) is replaced by **`lib/square_pos/`** and deleted cleanly in Phase 10.
