import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../service/pos_local_store.dart';
import '../../ui/models/product_item.dart';
import '../../ui/widgets/app_image.dart';
import '../../utils/currency_formatter.dart';
import '../../utils/quantity_formatter.dart';
import '../core/square_core.dart';

/// Authentic Square POS register catalog (list & signature colored-tile grid).
/// Long-press any item to pin or unpin from Favorites.
class RegisterCatalog extends StatelessWidget {
  const RegisterCatalog({
    super.key,
    required this.products,
    required this.grid,
    required this.onProductTap,
    required this.onToggleFavorite,
    required this.onOutOfStockTap,
    required this.favoriteCodes,
  });

  final List<ProductItem> products;
  final bool grid;
  final ValueChanged<ProductItem> onProductTap;
  final ValueChanged<ProductItem> onToggleFavorite;
  final ValueChanged<ProductItem> onOutOfStockTap;
  final Set<String> favoriteCodes;

  @override
  Widget build(BuildContext context) {
    SqThemeScope.watch(context);
    final store = context.watch<PosLocalStore>();
    final sw = store.languageCode == 'sw';

    Widget buildItem(BuildContext context, int index) {
      final item = products[index];
      final code = item.code?.trim() ?? '';
      final inCart = store.cartQuantityForProduct(item);
      final isAmount = item.isAmountOnly;
      final remaining = roundQuantity(
        store.availableStockForProduct(item) -
            (isAmount ? store.cartAmountForProduct(item) : inCart),
      );
      final unit = item.unit.trim().isEmpty ? 'Pcs' : item.unit.trim();
      final measured =
          !isAmount && (item.allowFractional || unit.toLowerCase() != 'pcs');
      final money = formatMoney(item.priceValue, store.profile.currency);
      final price = isAmount
          ? (sw ? 'Kwa pesa' : 'By amount')
          : measured
              ? '$money/$unit'
              : money;
      final available = isAmount || !item.trackStock || remaining > 0;
      final low = !isAmount &&
          item.trackStock &&
          available &&
          remaining <= store.storePreferences.lowStockThreshold;
      final isFavorite = code.isNotEmpty && favoriteCodes.contains(code);

      String stockLabel;
      Color stockColor = SqColors.inkMuted;
      if (isAmount) {
        if (!item.trackStock) {
          stockLabel = sw ? 'Wazi' : 'Open';
        } else if (remaining <= 0) {
          stockLabel = sw ? 'Salio limefikiwa' : 'Pool empty';
          stockColor = SqColors.warningFg;
        } else {
          stockLabel = '~${formatMoney(remaining, store.profile.currency)}';
        }
      } else if (!item.trackStock) {
        stockLabel = sw ? 'Wazi' : 'In stock';
      } else if (!available && inCart <= 0) {
        stockLabel = sw ? 'Imeisha' : 'Out of stock';
        stockColor = SqColors.negativeFg;
      } else if (!available) {
        stockLabel = sw ? 'Zote kwenye kapu' : 'All in sale';
      } else if (low) {
        stockLabel =
            '${sw ? 'Zimebaki' : 'Low'} · ${formatQuantity(remaining)} $unit';
        stockColor = SqColors.warningFg;
      } else {
        stockLabel = '${formatQuantity(remaining)} $unit';
      }

      final expiryBadge = item.isExpired
          ? (sw ? 'Imeisha muda!' : 'Expired!')
          : item.isExpiringSoon
              ? (sw
                  ? 'Siku ${item.daysUntilExpiry} kuisha'
                  : '${item.daysUntilExpiry}d expiry')
              : null;
      if (item.isExpired) {
        stockColor = SqColors.negativeFg;
      } else if (item.isExpiringSoon && stockColor == SqColors.inkMuted) {
        stockColor = SqColors.warningFg;
      }

      final pack = item.packSize;
      final packName = item.packName?.trim() ?? '';
      final subtitleText = [
        stockLabel,
        if (expiryBadge != null) expiryBadge,
        if (!isAmount && available && pack != null && pack > 1)
          '${packName.isEmpty ? (sw ? 'Pakiti' : 'Pack') : packName} (${formatQuantity(pack)})',
      ].join(' · ');

      final hasImage = item.imagePath?.trim().isNotEmpty == true;
      final tileTone = SqColors.toneFor(item.name);
      final tap = available ? onProductTap : onOutOfStockTap;
      final longPress = code.isEmpty ? null : () => onToggleFavorite(item);

      if (!grid) {
        final thumb = hasImage
            ? ClipRRect(
                borderRadius: BorderRadius.circular(SqRadius.sm),
                child: Image(
                  width: 44,
                  height: 44,
                  fit: BoxFit.cover,
                  image: appImageProvider(context, item.imagePath!),
                  errorBuilder: (_, __, ___) =>
                      SqMonogram(name: item.name, size: 44, colored: true),
                ),
              )
            : SqMonogram(name: item.name, size: 44, colored: true);

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => tap(item),
            onLongPress: longPress,
            child: Opacity(
              opacity: available || inCart > 0 ? 1.0 : 0.55,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
                child: Row(
                  children: [
                    thumb,
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SqText.rowTitle,
                                ),
                              ),
                              if (isFavorite) ...[
                                const SizedBox(width: 5),
                                Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: SqColors.inkMuted,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            subtitleText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                SqText.rowSubtitle.copyWith(color: stockColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          price,
                          textAlign: TextAlign.end,
                          style: SqText.rowAmount,
                        ),
                        if (inCart > 0) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: SqColors.primary,
                              borderRadius: const BorderRadius.all(
                                Radius.circular(99),
                              ),
                            ),
                            child: Text(
                              measured
                                  ? '${formatQuantity(inCart)} $unit'
                                  : '×${formatQuantity(inCart)}',
                              style: TextStyle(
                                color: SqColors.onPrimary,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      // Authentic Square POS Grid Tile (colored monogram header + crisp caption footer)
      return SqPressScale(
        scale: 0.97,
        child: Material(
          color: SqColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(SqRadius.md),
            side: BorderSide(
              color: inCart > 0 ? SqColors.primary : SqColors.border,
              width: inCart > 0 ? 2 : 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => tap(item),
            onLongPress: longPress,
            child: Opacity(
              opacity: available || inCart > 0 ? 1.0 : 0.52,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 56,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasImage)
                          Image(
                            fit: BoxFit.cover,
                            image: appImageProvider(context, item.imagePath!),
                            errorBuilder: (_, __, ___) => _TileColorBlock(
                              name: item.name,
                              color: tileTone,
                            ),
                          )
                        else
                          _TileColorBlock(
                            name: item.name,
                            color: tileTone,
                          ),
                        if (inCart > 0)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: SqColors.primary.withValues(alpha: 0.88),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '×${formatQuantity(inCart)}',
                                style: TextStyle(
                                  color: SqColors.onPrimary,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          )
                        else if (isFavorite)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: SqColors.primary.withValues(alpha: 0.45),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: SqColors.onPrimary,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 44,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            item.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SqText.rowTitle.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  price,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: SqText.rowAmount.copyWith(
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              if (!available ||
                                  low ||
                                  item.isExpired ||
                                  item.isExpiringSoon) ...[
                                const SizedBox(width: 4),
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: (!available || item.isExpired)
                                        ? SqColors.negativeFg
                                        : SqColors.warningDot,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (!grid) {
      return ListView.separated(
        key: const PageStorageKey('register-item-list'),
        itemCount: products.length,
        itemBuilder: buildItem,
        separatorBuilder: (_, __) =>
            Divider(height: 1, color: SqColors.hairline),
      );
    }
    return GridView.builder(
      key: const PageStorageKey('register-item-grid'),
      padding: const EdgeInsets.all(14),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 142,
      ),
      itemCount: products.length,
      itemBuilder: buildItem,
    );
  }
}

class _TileColorBlock extends StatelessWidget {
  const _TileColorBlock({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: Center(
        child: Text(
          SqColors.monogramFor(name),
          style: TextStyle(
            fontFamily: SqText.fontFamily,
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color.computeLuminance() > 0.55 ? Colors.black : Colors.white,
            letterSpacing: -0.3,
          ),
        ),
      ),
    );
  }
}
