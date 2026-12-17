import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/marketplace_models.dart';
import '../services/receipt_pdf_service.dart';
import '../state/marketplace_state.dart';
import '../theme/marketplace_theme.dart';
import '../widgets/aza_ui.dart';

/// Professional In-App Receipt Preview & PDF Download screen matching Aza POS's
/// `SquareReceiptPreviewScreen` monochrome editorial design.
class OrderReceiptScreen extends StatefulWidget {
  const OrderReceiptScreen({super.key, required this.order});

  final MarketplaceOrder order;

  @override
  State<OrderReceiptScreen> createState() => _OrderReceiptScreenState();
}

class _OrderReceiptScreenState extends State<OrderReceiptScreen> {
  bool _downloading = false;
  bool _sharing = false;
  File? _savedFile;

  Future<void> _downloadPdf(
    MarketplaceState state,
    MarketplaceShop? shop,
  ) async {
    if (_downloading) return;
    setState(() => _downloading = true);
    try {
      final file = await MarketplaceReceiptPdfService.downloadReceiptPdf(
        order: widget.order,
        shop: shop,
        customerName: state.customerName,
        sw: state.isSwahili,
      );
      if (!mounted) return;
      setState(() => _savedFile = file);
      showAzaToast(
        context,
        state.isSwahili
            ? 'Imehifadhiwa ${MarketplaceReceiptPdfService.fileNameFor(widget.order)}'
            : 'Saved ${MarketplaceReceiptPdfService.fileNameFor(widget.order)}',
      );
    } catch (_) {
      if (!mounted) return;
      showAzaToast(
        context,
        state.isSwahili
            ? 'Imeshindikana kuhifadhi risiti ya PDF'
            : 'Could not save PDF receipt',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Future<void> _sharePdf(
    MarketplaceState state,
    MarketplaceShop? shop,
  ) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final file = await MarketplaceReceiptPdfService.shareReceiptPdf(
        order: widget.order,
        shop: shop,
        customerName: state.customerName,
        sw: state.isSwahili,
      );
      if (!mounted) return;
      setState(() => _savedFile = file);
    } catch (_) {
      if (!mounted) return;
      showAzaToast(
        context,
        state.isSwahili
            ? 'Haiwezi kushiriki PDF kwa sasa'
            : 'Unable to share PDF right now',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MarketplaceState>();
    final sw = state.isSwahili;
    final order = widget.order;
    final shop = state.shopById(order.shopId);
    final dateText =
        DateFormat('d MMM yyyy · HH:mm').format(order.createdAt.toLocal());
    final totalUnits = order.items.fold<int>(0, (sum, i) => sum + i.quantity);

    return Scaffold(
      backgroundColor: MarketplaceTheme.homeCanvas,
      body: Column(
        children: [
          AzaTopBar(
            title: sw ? 'Risiti' : 'Receipt',
            subtitle: order.id,
            showBack: true,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                // Crisp editorial paper receipt card matching Aza POS PDF format
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                  decoration: BoxDecoration(
                    color: MarketplaceTheme.surface,
                    borderRadius: BorderRadius.circular(AzaRadius.lg),
                    boxShadow: MarketplaceTheme.cardShadow,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header: Aza logo + Shop identity + black RECEIPT pill
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Image.asset(
                            'assets/images/app_logo.png',
                            width: 34,
                            height: 34,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  order.shopName,
                                  style: AzaText.pageTitle.copyWith(
                                    fontSize: 19,
                                  ),
                                ),
                                if (shop != null &&
                                    shop.address.trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(shop.address, style: AzaText.caption),
                                ],
                                if (shop?.phone != null &&
                                    shop!.phone!.trim().isNotEmpty) ...[
                                  const SizedBox(height: 1),
                                  Text(shop.phone!, style: AzaText.caption),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: MarketplaceTheme.primary,
                              borderRadius:
                                  BorderRadius.circular(AzaRadius.pill),
                            ),
                            child: Text(
                              sw ? 'RISITI' : 'RECEIPT',
                              style: const TextStyle(
                                fontFamily: AzaText.fontFamily,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(
                          height: 1.5,
                          thickness: 1.5,
                          color: MarketplaceTheme.primary,
                        ),
                      ),

                      // Clean metadata band matching Aza POS #F7F7F7 strip
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: MarketplaceTheme.surfaceSubtle,
                          borderRadius: BorderRadius.circular(AzaRadius.md),
                        ),
                        child: Column(
                          children: [
                            _MetaRow(
                              label: sw ? 'Risiti #' : 'Receipt #',
                              value: order.id,
                            ),
                            _MetaRow(
                              label: sw ? 'Tarehe' : 'Date',
                              value: dateText,
                            ),
                            _MetaRow(
                              label: sw ? 'Mteja' : 'Customer',
                              value: state.customerName,
                            ),
                            if (order.customerPhone.trim().isNotEmpty)
                              _MetaRow(
                                label: sw ? 'Simu' : 'Phone',
                                value: order.customerPhone.trim(),
                              ),
                            _MetaRow(
                              label: sw ? 'Uwasilishaji' : 'Fulfilment',
                              value: order.fulfilment == FulfilmentType.delivery
                                  ? (sw ? 'Usafiri wa Bolt' : 'Bolt Delivery')
                                  : (sw ? 'Kuchukua Dukani' : 'Shop Pickup'),
                            ),
                            _MetaRow(
                              label: sw ? 'Idadi ya bidhaa' : 'Items',
                              value: '$totalUnits',
                              last: order.deliveryAddress == null ||
                                  order.deliveryAddress!.trim().isEmpty,
                            ),
                            if (order.deliveryAddress != null &&
                                order.deliveryAddress!.trim().isNotEmpty)
                              _MetaRow(
                                label: sw ? 'Anuani' : 'Deliver to',
                                value: order.deliveryAddress!.trim(),
                                last: true,
                              ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 18),

                      // Editorial Item / Amount column header
                      Container(
                        padding: const EdgeInsets.only(bottom: 7),
                        decoration: const BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: MarketplaceTheme.primary,
                              width: 1,
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                sw ? 'BIDHAA' : 'ITEM',
                                style: AzaText.sectionLabel,
                              ),
                            ),
                            Text(
                              sw ? 'KIASI' : 'AMOUNT',
                              style: AzaText.sectionLabel,
                            ),
                          ],
                        ),
                      ),

                      for (final item in order.items)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          decoration: const BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: MarketplaceTheme.hairline,
                              ),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${item.brand} ${item.name}',
                                      style: AzaText.rowTitle.copyWith(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${item.quantity} × ${formatTzs(item.priceTzs)} · ${item.sizeLabel}',
                                      style: AzaText.caption,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                formatTzs(item.lineTotalTzs),
                                style: AzaText.rowAmount.copyWith(fontSize: 14),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 14),

                      // Totals summary block
                      _MetaRow(
                        label: sw ? 'Jumla ndogo' : 'Subtotal',
                        value: formatTzs(order.subtotalTzs),
                      ),
                      _MetaRow(
                        label: order.fulfilment == FulfilmentType.delivery
                            ? (sw ? 'Usafiri' : 'Delivery')
                            : (sw ? 'Kuchukua dukani' : 'Shop pickup'),
                        value: order.deliveryFeeTzs == 0
                            ? (sw ? 'Bure' : 'Free')
                            : formatTzs(order.deliveryFeeTzs),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                          height: 1.4,
                          thickness: 1.4,
                          color: MarketplaceTheme.primary,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            sw ? 'Jumla' : 'Total',
                            style: AzaText.pageTitle.copyWith(fontSize: 20),
                          ),
                          const Spacer(),
                          Text(
                            formatTzs(order.totalTzs),
                            style: AzaText.kpiValue.copyWith(fontSize: 20),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _MetaRow(
                        label: sw ? 'Malipo' : 'Payment method',
                        value: order.paymentMethod.label,
                        last: true,
                      ),

                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Divider(height: 1),
                      ),
                      Text(
                        sw
                            ? 'Asante kwa kununua kupitia Aza Market · Imeunganishwa na Aza POS'
                            : 'Thank you for shopping via Aza Market · Connected to Aza POS',
                        textAlign: TextAlign.center,
                        style: AzaText.caption,
                      ),
                    ],
                  ),
                ),

                if (_savedFile != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: MarketplaceTheme.positiveBg,
                      borderRadius: BorderRadius.circular(AzaRadius.md),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 18,
                          color: MarketplaceTheme.positiveFg,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            sw
                                ? 'Imepakuliwa ${MarketplaceReceiptPdfService.fileNameFor(order)}'
                                : 'Downloaded ${MarketplaceReceiptPdfService.fileNameFor(order)}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AzaText.label.copyWith(
                              fontSize: 12.5,
                              color: MarketplaceTheme.positiveFg,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Pinned Aza POS Receipt Action Footer
          Container(
            decoration: const BoxDecoration(
              color: MarketplaceTheme.surface,
              border: Border(top: BorderSide(color: MarketplaceTheme.divider)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                child: Row(
                  children: [
                    AzaSecondaryPillButton(
                      icon: Icons.ios_share_rounded,
                      label: sw ? 'Shiriki PDF' : 'Share PDF',
                      onPressed:
                          _sharing ? null : () => _sharePdf(state, shop),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AzaPrimaryPillButton(
                        busy: _downloading,
                        icon: Icons.download_rounded,
                        label: sw ? 'Pakua Risiti PDF' : 'Download PDF Receipt',
                        onPressed: _downloading
                            ? null
                            : () => _downloadPdf(state, shop),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({
    required this.label,
    required this.value,
    this.last = false,
  });

  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AzaText.caption),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AzaText.label.copyWith(fontSize: 12.5),
            ),
          ),
        ],
      ),
    );
  }
}
