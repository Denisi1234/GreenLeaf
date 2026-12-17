import 'package:flutter/material.dart';

import '../theme/marketplace_theme.dart';
import 'aza_ui.dart';

String productPhotoAsset(String skuKey, String category) {
  final k = skuKey.toLowerCase();
  final c = category.toLowerCase();
  if (k.contains('oil') || k.contains('korie') || c.contains('cooking')) {
    return 'assets/images/prod_oil.jpg';
  }
  if (k.contains('milk') ||
      k.contains('mango') ||
      k.contains('juice') ||
      k.contains('water') ||
      c.contains('drink') ||
      c.contains('dairy')) {
    return 'assets/images/prod_drinks.jpg';
  }
  if (k.contains('sembe') ||
      k.contains('rice') ||
      k.contains('flour') ||
      k.contains('sugar') ||
      c.contains('grain') ||
      c.contains('pantry')) {
    return 'assets/images/prod_grains.jpg';
  }
  return 'assets/images/prod_oil.jpg';
}

String shopPhotoAsset(String shopId) {
  final id = shopId.toLowerCase();
  if (id.contains('sinza')) return 'assets/images/prod_grains.jpg';
  if (id.contains('kinondoni')) return 'assets/images/prod_drinks.jpg';
  if (id.contains('kariakoo')) return 'assets/images/hero_banner.jpg';
  return 'assets/images/shop_store.jpg';
}

const String heroBannerAsset = 'assets/images/hero_banner.jpg';

class ProductPhoto extends StatelessWidget {
  const ProductPhoto({
    super.key,
    required this.skuKey,
    required this.category,
    this.width,
    this.height,
    this.radius = 12,
    this.fit = BoxFit.contain,
  });

  final String skuKey;
  final String category;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final asset = productPhotoAsset(skuKey, category);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        asset,
        width: width,
        height: height,
        fit: fit,
        cacheWidth: 320,
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => Image.asset(
          'assets/images/prod_oil.jpg',
          width: width,
          height: height,
          fit: fit,
          cacheWidth: 320,
          errorBuilder: (_, _, _) => Container(
            width: width,
            height: height,
            color: MarketplaceTheme.mutedSurface,
            alignment: Alignment.center,
            child: Icon(
              iconForCategory(category),
              size: 24,
              color: MarketplaceTheme.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class ShopPhoto extends StatelessWidget {
  const ShopPhoto({
    super.key,
    required this.shopId,
    this.width,
    this.height,
    this.radius = 10,
    this.fit = BoxFit.cover,
  });

  final String shopId;
  final double? width;
  final double? height;
  final double radius;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.asset(
        shopPhotoAsset(shopId),
        width: width,
        height: height,
        fit: fit,
        cacheWidth: 720,
        frameBuilder: (context, child, frame, wasSync) {
          if (wasSync) return child;
          return AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            child: child,
          );
        },
        errorBuilder: (_, _, _) => Container(
          width: width,
          height: height,
          color: MarketplaceTheme.mutedSurface,
          alignment: Alignment.center,
          child: const Icon(
            AzaIcons.shop,
            size: 28,
            color: MarketplaceTheme.ink,
          ),
        ),
      ),
    );
  }
}

class MinimalThumb extends StatelessWidget {
  const MinimalThumb({
    super.key,
    required this.icon,
    this.size = 56,
    this.iconSize = 24,
    this.radius = 12,
  });

  final IconData icon;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: MarketplaceTheme.mutedSurface,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: MarketplaceTheme.ink,
      ),
    );
  }
}

IconData iconForCategory(String category) {
  final c = category.toLowerCase();
  if (c.contains('oil') || c.contains('cooking')) return Icons.opacity_outlined;
  if (c.contains('grain') || c.contains('flour')) return Icons.grain;
  if (c.contains('dairy') || c.contains('drink')) return Icons.local_drink_outlined;
  if (c.contains('household')) return Icons.cleaning_services_outlined;
  if (c.contains('pantry') || c.contains('staple')) return Icons.kitchen_outlined;
  return Icons.inventory_2_outlined;
}
